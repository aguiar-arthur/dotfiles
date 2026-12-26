local formulas = require("dotfiles.org.math")
local run = require("dotfiles.org.run")

local M = {}

M.setup_run = run.setup
M.setup_math = formulas.setup

function M.name_keys()
  local ok, wk = pcall(require, "which-key")
  if ok then
    wk.add({
      buffer = 0,
      { "<localleader>b", group = "code blocks" },
      { "<localleader>i", group = "insert / date" },
      { "<localleader>l", group = "links" },
      { "<localleader>m", group = "formulas" },
      { "<localleader>n", group = "note" },
      { "<localleader>x", group = "clock / effort" },
    })
  end
end

function M.clear_formulas()
  local removed = formulas.clear_cache()
  vim.api.nvim_exec_autocmds("BufWritePost", { buffer = 0 })
  vim.notify(("Cleared %d formula files"):format(removed), vim.log.levels.INFO)
end

return M
