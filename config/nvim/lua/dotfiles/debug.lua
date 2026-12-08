local M = {}

function M.conditional_breakpoint()
  vim.ui.input({ prompt = "Condition: " }, function(condition)
    if condition and condition ~= "" then
      require("dap").set_breakpoint(condition)
    end
  end)
end

function M.log_point()
  vim.ui.input({ prompt = "Log message: " }, function(message)
    if message and message ~= "" then
      require("dap").set_breakpoint(nil, nil, message)
    end
  end)
end

function M.eval_selection()
  local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
  require("dap-view").hover(table.concat(lines, "\n"))
end

local function python_adapter(callback)
  local adapter = vim.fn.exepath("debugpy-adapter")
  if adapter == "" then
    vim.notify("debugpy is not installed: :MasonInstall debugpy", vim.log.levels.ERROR)
    return
  end
  callback({ type = "executable", command = adapter })
end

function M.setup()
  local dap = require("dap")
  dap.adapters.python = python_adapter
  require("dap-view").setup({
    auto_toggle = "open",
    winbar = { default_section = "scopes" },
  })
  dap.configurations.python = {
    {
      type = "python",
      request = "launch",
      name = "Launch this file",
      program = "${file}",
      pythonPath = require("dotfiles.lang.python").path,
      console = "integratedTerminal",
    },
  }
  for name, sign in pairs(require("dotfiles.icons").DEBUG) do
    vim.fn.sign_define(name, sign)
  end
end

return M
