local map = vim.keymap.set
local function o(desc, extra)
  return vim.tbl_extend("force", { silent = true, desc = desc }, extra or {})
end

map("n", "<leader>q", "<cmd>q<CR>", o("Quit"))
map("n", "<leader>s", "<cmd>w<CR>", o("Save"))
local clear_cursors =
  "lua vim.api.nvim_buf_clear_namespace(0, vim.api.nvim_create_namespace('nvim.multicursor'), 0, -1)"
map(
  "n",
  "<Esc>",
  "<cmd>nohlsearch<Bar>" .. clear_cursors .. "<CR>",
  o("Clear search highlight and extra cursors")
)
map("n", "<leader>?", "<cmd>WhichKey<CR>", o("Show key bindings"))

map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", o("Down", { expr = true }))
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", o("Up", { expr = true }))

map("x", "<", "<gv", o("Indent left (keep selection)"))
map("x", ">", ">gv", o("Indent right (keep selection)"))
local at_edge = [[ | catch /^Vim\%((\a\+)\)\=:E16:/ | endtry<CR>]]
local reselect_at_edge = [[ | catch /^Vim\%((\a\+)\)\=:E16:/ | execute 'normal! gv' | endtry<CR>]]
map(
  "n",
  "<A-j>",
  [[<cmd>try | execute 'move .+' . v:count1 | execute 'normal! ==']] .. at_edge,
  o("Move line down")
)
map(
  "n",
  "<A-k>",
  [[<cmd>try | execute 'move .-' . (v:count1 + 1) | execute 'normal! ==']] .. at_edge,
  o("Move line up")
)
map(
  "x",
  "<A-j>",
  [[:<C-u>try | execute "'<,'>move '>+" . v:count1 | execute 'normal! gv=gv']] .. reselect_at_edge,
  o("Move selection down")
)
map(
  "x",
  "<A-k>",
  [[:<C-u>try | execute "'<,'>move '<-" . (v:count1 + 1) | execute 'normal! gv=gv']]
    .. reselect_at_edge,
  o("Move selection up")
)
map("i", ",", ",<c-g>u", o("Undo breakpoint"))
map("i", ".", ".<c-g>u", o("Undo breakpoint"))

map("x", "<leader>cs", function()
  require("dotfiles.share").selection()
end, o("Share selection (path and code block)"))
map("n", "<leader>cs", "V<leader>cs", { remap = true, desc = "Share line (path and code block)" })
map("n", "<leader>cf", function()
  require("dotfiles.share").file()
end, o("Share file (path and code block)"))
map("n", "<leader>cp", function()
  require("dotfiles.share").path()
end, o("Copy path (from the git root)"))
map("n", "<leader>cP", function()
  require("dotfiles.share").path(true)
end, o("Copy full path"))
map({ "n", "x" }, "<leader>cl", function()
  require("dotfiles.share").link()
end, o("Copy permalink (line or selection)"))

map("n", "<leader>mm", function()
  require("dotfiles.project").run()
end, o("Run the project's command"))
map("n", "<leader>mc", function()
  require("dotfiles.project").ask()
end, o("Choose the project's command"))
map("n", "<leader>mq", function()
  require("dotfiles.project").stop()
end, o("Stop the project's command"))

map("n", "<leader>bd", function()
  require("dotfiles.buffers").close_buffer()
end, o("Close buffer"))
map("n", "<leader>bo", function()
  require("dotfiles.buffers").close_buffers("other")
end, o("Close other buffers"))
map("n", "<leader>bD", function()
  require("dotfiles.buffers").close_buffers("all")
end, o("Close all buffers"))

local function diagnostic_jump(count, severity)
  return function()
    vim.diagnostic.jump({ count = count, severity = severity })
  end
end
local error_only = vim.diagnostic.severity.ERROR
map("n", "]d", diagnostic_jump(1), o("Next diagnostic"))
map("n", "[d", diagnostic_jump(-1), o("Previous diagnostic"))
map("n", "]e", diagnostic_jump(1, error_only), o("Next error"))
map("n", "[e", diagnostic_jump(-1, error_only), o("Previous error"))
