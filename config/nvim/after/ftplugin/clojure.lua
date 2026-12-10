vim.keymap.set({ "n", "x", "o" }, "<Tab>", "%", {
  buffer = 0,
  silent = true,
  desc = "Jump to the matching bracket",
})

-- why: a quote opens a form here, not a string, and mini.pairs would close it
vim.keymap.set("i", "'", "'", { buffer = 0 })

local ok, wk = pcall(require, "which-key")
if ok then
  wk.add({
    buffer = 0,
    { "<localleader>c", group = "connect" },
    { "<localleader>ca", group = "auto-REPL" },
    { "<localleader>e", group = "evaluate" },
    { "<localleader>ec", group = "evaluate into a comment" },
    { "<localleader>l", group = "log" },
    { "<localleader>r", group = "refresh" },
    { "<localleader>s", group = "nREPL session" },
    { "<localleader>v", group = "view" },
    { "<localleader>x", group = "macroexpand" },
  })
end
