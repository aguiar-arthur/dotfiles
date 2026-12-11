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

T.case("running a block", function()
  local sent
  T.stub(package.loaded, "sniprun.api", {
    run_range = function(from, to)
      sent = { from, to }
    end,
  })
  vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(false, true))
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "#+begin_src bash", "a=1", "echo $a", "#+end_src" })
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  require("dotfiles.org").run_block()
  T.eq("org: ,be sends every line of the body to sniprun", sent, { 2, 3 })
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  require("dotfiles.org").run_block()
  T.eq("org: on the begin line the range starts there", sent, { 1, 3 })
end)

T.case("a block running with sniprun", function()
  local drawn
  local sniprun = { notify = function() end }
  local display = {
    display_virt_line = function(_, _, message)
      drawn = message
    end,
  }
  T.stub(package.loaded, "sniprun", sniprun)
  T.stub(package.loaded, "sniprun.display", display)
  require("dotfiles.snip").setup()
  vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(false, true))
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "#+begin_src bash", "sleep 9", "#+end_src" })
  local ns = vim.api.nvim_create_namespace("sniprun")
  local function shown()
    return vim.tbl_map(function(mark)
      return { mark[2], mark[4].virt_lines[2][1][1] }
    end, vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true }))
  end
  sniprun.notify("run", 2, 2)
  local first = shown()
  T.eq("org: a mark under the last line says it is running", {
    #first,
    first[1] and first[1][1],
    first[1] and first[1][2]:find("running", 1, true) ~= nil,
  }, { 1, 1, true })
  vim.wait(250)
  T.eq("org: and turns", shown()[1][2] ~= first[1][2], true)
  display.display_virt_line(ns, 1, "out\n\n", "Ok")
  T.eq("org: the result takes it away, under a row of air", { shown(), drawn }, { {}, "\nout" })
  sniprun.notify("run", 2, 2)
  vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
  vim.wait(250)
  T.eq("org: cleared, it stays cleared", shown(), {})
end)

T.case("the Org folder", function()
  local org = require("dotfiles.org")
  local picked, warned = {}, nil
  T.stub(vim, "notify", function(message)
    warned = message
  end)
  local function pick(path)
    picked[#picked + 1] = path
  end
  local here = T.dir({})
  org.in_folder(here .. "/missing", pick)
  T.eq("org: with no folder yet it picks nothing and says how", {
    #picked,
    warned and warned:find("Space n c", 1, true) ~= nil,
  }, { 0, true })
  org.in_folder(here, pick)
  T.eq("org: with the folder it picks there", picked, { here })
end)

T.case("block jumps", function()
  local org = require("dotfiles.org")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_current_buf(buf)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    "* Heading",
    "#+begin_src bash",
    "echo a",
    "#+end_src",
    "  #+BEGIN_QUOTE",
    "said",
    "#+end_quote",
    "#+begin_example",
    "x",
    "#+end_example",
  })
  local function row()
    return vim.api.nvim_win_get_cursor(0)[1]
  end
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  org.jump_block(true)
  T.eq("org: ]k goes to the next block's begin line", row(), 2)
  org.jump_block(true)
  T.eq("org: also an indented, upper-case one", row(), 5)
  org.jump_block(false)
  T.eq("org: [k goes back", row(), 2)
  org.jump_block(true, 2)
  T.eq("org: a count skips blocks", row(), 8)
  org.jump_block(true)
  T.eq("org: past the last block it stays", row(), 8)
end)

T.done()
