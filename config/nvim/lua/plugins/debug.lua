local debuggable = { "python" }

local function dap(method)
  return function()
    require("dap")[method]()
  end
end

local function debug(name)
  return function()
    require("dotfiles.debug")[name]()
  end
end

local function key(lhs, rhs, desc, mode)
  return { "<localleader>" .. lhs, rhs, desc = desc, mode = mode, ft = debuggable }
end

return {
  {
    "mfussenegger/nvim-dap",
    dependencies = {
      "igorlfs/nvim-dap-view",
      "mason-org/mason.nvim",
    },
    keys = {
      key("db", dap("toggle_breakpoint"), "Toggle breakpoint"),
      key("dB", debug("conditional_breakpoint"), "Conditional breakpoint"),
      key("dp", debug("log_point"), "Log point"),
      key("dc", dap("continue"), "Continue / start"),
      key("dC", dap("run_to_cursor"), "Run to the cursor"),
      key("di", dap("step_into"), "Step into"),
      key("do", dap("step_over"), "Step over"),
      key("dO", dap("step_out"), "Step out"),
      key("dr", function()
        require("dap").repl.toggle()
      end, "Toggle REPL"),
      key("dl", dap("run_last"), "Run last"),
      key("dt", dap("terminate"), "Terminate"),
      key("dw", "<cmd>DapViewWatch<CR>", "Watch the expression under the cursor"),
      key("dw", ":DapViewWatch<CR>", "Watch the selection", "x"),
      key("du", function()
        require("dap-view").toggle(true)
      end, "Toggle the debug panels"),
      key("de", function()
        require("dap-view").hover()
      end, "Eval expression"),
      key("de", debug("eval_selection"), "Eval selection", "x"),
    },
    config = function()
      require("dotfiles.debug").setup()
    end,
  },
}
