local o = vim.opt_local

o.formatoptions:remove("t")

vim.keymap.set(
  "n",
  "<localleader>lw",
  "<cmd>VimtexCountWords<CR>",
  { buffer = true, silent = true, desc = "Count words" }
)

local ok, wk = pcall(require, "which-key")
if ok then
  local labels = {
    ll = "Compile (toggle continuous latexmk)",
    lS = "Compile once",
    lL = "Compile selection",
    lk = "Stop compiler",
    lK = "Stop all compilers",
    lv = "View PDF",
    lp = "Preview (toggle)",
    le = "Errors (quickfix)",
    lo = "Compiler output",
    lq = "vimtex log",
    lg = "Compiler status",
    lG = "Compiler status (all projects)",
    lt = "Table of contents",
    lT = "Toggle table of contents",
    la = "Context menu",
    li = "Project info",
    lI = "Project info (all projects)",
    ls = "Toggle main file",
    lc = "Clean aux files",
    lC = "Clean aux + output files",
    lx = "Reload vimtex",
    lX = "Reload project state",
  }
  local spec = { { "<localleader>l", group = "vimtex (LaTeX)", buffer = 0 } }
  for lhs, desc in pairs(labels) do
    spec[#spec + 1] = { "<localleader>" .. lhs, desc = desc, buffer = 0 }
  end
  wk.add(spec)
end
