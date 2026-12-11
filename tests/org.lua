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
  T.stub(package.loaded, "dotfiles.snip", {
    run = function(from, to)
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
  local sent, answer, close, warned, resets = {}, nil, nil, nil, 0
  T.stub(package.loaded, "sniprun", {
    reset = function()
      resets = resets + 1
    end,
  })
  T.stub(package.loaded, "sniprun.api", {
    run_range = function(from, to)
      sent[#sent + 1] = { from, to }
    end,
    register_listener = function(f)
      answer = f
    end,
    register_closer = function(f)
      close = f
    end,
  })
  T.stub(vim, "notify", function(message)
    warned = message
  end)
  local snip = require("dotfiles.snip")
  snip.setup()
  vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(false, true))
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "#+begin_src bash", "sleep 9", "#+end_src" })
  local ns = vim.api.nvim_create_namespace("dotfiles_snip")
  local function shown()
    local rows = {}
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })) do
      for _, line in ipairs(mark[4].virt_lines or {}) do
        rows[#rows + 1] = line[1][1]
      end
    end
    return rows
  end
  snip.run(2, 2)
  local first = shown()
  T.eq("org: under the block, a row of air and a mark that it is running", {
    first[1],
    first[2] and first[2]:find("running", 1, true) ~= nil,
  }, { "", true })
  vim.wait(250)
  T.eq("org: and the mark turns", shown()[2] ~= first[2], true)
  snip.run(2, 2)
  T.eq("org: a second block waits its turn, and is told so", {
    #sent,
    warned and warned:find("already running", 1, true) ~= nil,
  }, { 1, true })
  answer({ status = "ok", message = "out\nput\n\n" })
  T.eq("org: the answer takes the mark's place, air around it", shown(), { "", "out", "put", "" })
  vim.wait(250)
  T.eq("org: and stays", shown(), { "", "out", "put", "" })
  snip.run(2, 2)
  answer({ status = "ok", message = "" })
  T.eq("org: nothing printed, nothing left", shown(), {})
  close()
  T.eq("org: clearing with nothing running leaves sniprun alone", resets, 0)
  snip.run(2, 2)
  close()
  T.eq("org: clearing a running block stops sniprun", { shown(), resets }, { {}, 1 })
  warned = nil
  answer({ status = "error", message = "late" })
  T.eq("org: an answer with no block waiting is only shown", { shown(), warned }, { {}, "late" })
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
