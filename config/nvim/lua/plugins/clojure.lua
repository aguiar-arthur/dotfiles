local call = require("dotfiles.call")

local function key(lhs, rhs, desc)
  return { "<localleader>" .. lhs, rhs, desc = desc, ft = "clojure" }
end

local function repl(name)
  return call("dotfiles.clojure.repl", name)
end

local function debug(input)
  return "<cmd>ConjureCljDebugInput " .. input .. "<CR>"
end

return {
  {
    "Olical/conjure",
    ft = "clojure",
    keys = {
      key("cj", repl("jack_in"), "Start the REPL and connect (jack-in)"),
      key("ct", repl("toggle_repl"), "Show or hide the REPL window"),
      key("cq", repl("stop_repl"), "Stop the REPL"),
      key("dd", "<cmd>ConjureCljDebugInit<CR>", "Start the debugger (then eval a #break form)"),
      key("di", debug("in"), "Step into"),
      key("do", debug("next"), "Step over"),
      key("dO", debug("out"), "Step out"),
      key("dc", debug("continue"), "Continue"),
      key("dl", debug("locals"), "Locals"),
      key("dv", debug("inspect"), "Inspect a value"),
      key("dt", debug("quit"), "Terminate"),
    },
    init = function()
      vim.g["conjure#filetypes"] = { "clojure" }
      vim.g["conjure#mapping#doc_word"] = false
      vim.g["conjure#mapping#def_word"] = false
      vim.g["conjure#client#clojure#nrepl#connection#auto_repl#enabled"] = false
      vim.g["conjure#highlight#enabled"] = true
      vim.g["conjure#log#hud#border"] = "rounded"
      require("dotfiles.clojure.tests").watch()
    end,
  },
  { "julienvincent/nvim-paredit", ft = "clojure", opts = { indent = { enabled = true } } },
}
