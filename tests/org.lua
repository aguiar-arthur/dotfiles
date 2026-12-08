local T = dofile(vim.env.DOT .. "/tests/lib.lua")

T.case("code blocks", function()
  local org = require("dotfiles.org")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    "* Heading",
    "#+begin_src bash",
    "echo a",
    "#+END_SRC",
    "text",
    "#+BEGIN_SRC python",
    "print(1)",
  })
  T.eq("org: inside a block, its delimiters", { org.block(buf, 3) }, { 2, 4 })
  T.eq("org: on the begin line", { org.block(buf, 2) }, { 2, 4 })
  T.eq("org: on the end line", { org.block(buf, 4) }, { 2, 4 })
  T.eq("org: outside any block, none", { org.block(buf, 5) }, {})
  T.eq("org: above every block, none", { org.block(buf, 1) }, {})
  T.eq("org: a block never closed, none", { org.block(buf, 7) }, {})
end)

T.done()
