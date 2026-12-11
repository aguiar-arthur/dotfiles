local T = dofile(vim.env.DOT .. "/tests/lib.lua")
local G = loadfile(vim.env.DOT .. "/tests/git_lib.lua")(T)

local buffers = G.buffers
local jump = G.jump
local review = G.review
local tabline = G.tabline
local root = G.root
local event = G.event
local new_review = G.new_review
local settle = G.settle
local reset = G.reset
local capture = G.capture
local session = G.session

T.case("git: the review variable", function()
  local first = reset()
  T.eq("git: a tab is not a review", review.is(), false)
  local review_tab = new_review()
  T.eq("git: CodeDiffOpen marks its tab a review", review.is(review_tab), true)
  T.eq("git: other tabs are not", review.is(first), false)
  event("CodeDiffClose", review_tab)
  T.eq("git: CodeDiffClose unmarks it", review.is(review_tab), false)
  vim.cmd("silent! tabonly")
end)

T.case("git: the editing tab", function()
  local first = reset()
  vim.cmd("edit " .. root .. "/src/a.py")
  local editing = vim.api.nvim_get_current_win()
  vim.cmd("vsplit | enew")
  vim.bo.buftype = "nofile"
  local review_tab = new_review()
  local picker = vim.api.nvim_get_current_win()
  T.eq("git: a file from a review opens in the tab before it", jump.edit_win(review_tab), editing)
  T.eq("git: and focus stays in the review", vim.api.nvim_get_current_win(), picker)
  vim.cmd.tabmove(0)
  local made = jump.edit_win(review_tab)
  T.eq(
    "git: a review in the first tab gets a tab before it",
    vim.api.nvim_tabpage_get_number(vim.api.nvim_win_get_tabpage(made)),
    1
  )
  local second = new_review()
  made = jump.edit_win(second)
  T.eq("git: never a review's window", review.is(vim.api.nvim_win_get_tabpage(made)), false)
  T.eq(
    "git: but a new tab just before it",
    vim.api.nvim_tabpage_get_number(vim.api.nvim_win_get_tabpage(made)) + 1,
    vim.api.nvim_tabpage_get_number(second)
  )

  vim.api.nvim_set_current_tabpage(first)
  vim.cmd("tabonly | only | enew")
  vim.bo.buftype = "nofile"
  review_tab = new_review()
  made = jump.edit_win(review_tab)
  T.eq("git: a tab with no file window gets a new tab after it", {
    vim.api.nvim_tabpage_get_number(vim.api.nvim_win_get_tabpage(made)),
    #vim.api.nvim_list_tabpages(),
  }, { 2, 3 })
  vim.cmd("silent! tabonly")
end)

T.case("git: the focused window of the editing tab", function()
  reset()
  vim.cmd("edit " .. root .. "/src/a.py")
  vim.cmd("vsplit " .. root .. "/src/b.py")
  local focused = vim.api.nvim_get_current_win()
  local review_tab = new_review()
  T.eq(
    "git: a file from a review goes to the window that had the focus",
    jump.edit_win(review_tab),
    focused
  )
  vim.cmd("silent! tabonly")
end)

T.case("git: where a picked item goes", function()
  reset()
  vim.cmd("edit " .. root .. "/src/a.py")
  local editing = vim.api.nvim_get_current_win()
  T.eq("git: outside a review a pick stays put", jump.pick_win({ main = editing }, {}), nil)
  local review_tab = new_review()
  vim.cmd("edit " .. root .. "/src/c.py")
  local side = vim.api.nvim_get_current_win()
  local other = { file = root .. "/src/d.py" }

  local same = { main = side }
  T.eq(
    "git: the file the review shows stays in the review",
    { jump.pick_win(same, { file = root .. "/src/c.py" }), same.main },
    { nil, side }
  )
  T.eq(
    "git: so does an item of that buffer",
    jump.pick_win({ main = side }, { buf = vim.api.nvim_get_current_buf() }),
    nil
  )

  local open = { main = side, shown = true }
  T.eq("git: a listed pick goes to the editing tab", jump.pick_win(open, other), editing)
  T.eq(
    "git: its picker keeps the focus until it closes",
    { open.main, vim.api.nvim_get_current_win() },
    { editing, side }
  )

  local single = { main = side, shown = false }
  T.eq("git: a pick with one result goes there too", jump.pick_win(single, other), editing)
  T.eq(
    "git: and moves the focus, since no picker window will",
    vim.api.nvim_get_current_win(),
    editing
  )
  vim.api.nvim_set_current_tabpage(review_tab)
  vim.cmd("silent! tabonly")
end)

T.case("git: one review at a time", function()
  reset()
  local older = new_review()
  settle()
  T.eq("git: a review alone stays", review.is(older), true)
  local newer = new_review()
  settle()
  T.eq("git: a new review closes the one before", vim.api.nvim_tabpage_is_valid(older), false)
  T.eq("git: and stays", review.is(newer), true)
  vim.cmd("silent! tabonly")
end)

T.case("git: the tab line", function()
  reset()
  vim.cmd("edit " .. root .. "/src/a.py")
  local line = function()
    local text = vim.api.nvim_eval_statusline(tabline.render(), { use_tabline = true }).str
    return vim.trim(text:gsub("[\128-\255]+", ""):gsub("%s+", " "))
  end
  T.eq("git: a tab shows its file", line(), "a.py")
  review.expect("origin/main...")
  local review_tab = new_review()
  T.eq("git: a review of your branch says so", line(), "a.py branch origin/main")
  T.eq(
    "git: and its commits only, apart",
    { review.title(review_tab), vim.t[review_tab].review_label },
    { "branch ↔ origin/main", "origin/main..." }
  )
  vim.api.nvim_tabpage_set_var(review_tab, "review_label", "origin/main...HEAD")
  T.eq("git: with its own title", review.title(review_tab), "commits ↔ origin/main")
  vim.api.nvim_tabpage_set_var(review_tab, "review_label", "file main...")
  T.eq("git: any other label stays as it is", review.title(review_tab), "review: file main...")
  event("CodeDiffClose", review_tab)
  vim.cmd("tabclose")
  vim.fn.histadd("cmd", "CodeDiff main HEAD~2")
  new_review()
  T.eq("git: or what was typed", line(), "a.py review: main HEAD~2")
  vim.cmd("silent! tabonly")
  vim.fn.histadd("cmd", "echo")
  vim.t.review = nil
  vim.cmd("enew")
  T.eq("git: an empty tab has no file", line(), "[No Name]")
  vim.cmd("edit " .. root .. "/src/a.py")
  local tab_float = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {
    relative = "editor",
    row = 1,
    col = 1,
    width = 5,
    height = 1,
  })
  T.eq("git: a float in the tab does not rename it", line(), "a.py")
  vim.api.nvim_win_close(tab_float, true)
  local plain_review = vim.api.nvim_get_current_tabpage()
  review.mark(plain_review, "explorer")
  T.eq("git: a plain :CodeDiff is the working tree", review.label(plain_review), "working tree")
  review.unmark(plain_review)
end)

T.case("git: Space g q", function()
  local first = reset()
  new_review()
  vim.api.nvim_set_current_tabpage(first)
  review.close()
  T.eq("git: Space g q before a review closes it", #vim.api.nvim_list_tabpages(), 1)
  new_review()
  review.close()
  T.eq("git: Space g q in a review closes it", #vim.api.nvim_list_tabpages(), 1)
  capture(review.close)
  T.eq("git: Space g q without a review says so", G.warned, "No review is open")
  event("CodeDiffOpen", vim.api.nvim_get_current_tabpage())
  review.close()
  T.eq(
    "git: Space g q on a review alone leaves a new tab",
    { #vim.api.nvim_list_tabpages(), review.is() },
    { 1, false }
  )
end)

T.case("git: a session is saved without its reviews", function()
  local kept = reset()
  for _ = 1, 2 do
    vim.cmd("$tabnew")
    vim.t.review = true
  end
  require("lazy").load({ plugins = { "persistence.nvim" } })
  vim.api.nvim_exec_autocmds("User", { pattern = "PersistenceSavePre" })
  T.eq("git: saving a session closes every review first", vim.api.nvim_list_tabpages(), { kept })
end)

T.case("git: Space b d, Space b o and Space b D", function()
  local first = reset()
  vim.cmd("edit " .. root .. "/src/a.py")
  local file, editing = vim.api.nvim_get_current_buf(), vim.api.nvim_get_current_win()

  new_review()
  vim.api.nvim_set_current_buf(file)
  buffers.close_buffer()
  T.eq("git: Space b d in a review closes it", #vim.api.nvim_list_tabpages(), 1)
  local review_tab = new_review()
  vim.api.nvim_set_current_buf(file)
  vim.api.nvim_set_current_tabpage(first)
  vim.api.nvim_set_current_win(editing)
  capture(buffers.close_buffer)
  T.eq(
    "git: Space b d on a file a review shows keeps it",
    { G.warned, vim.api.nvim_win_get_buf(editing) },
    { "A review shows this file: close the review first (Space g q)", file }
  )
  vim.cmd("enew")
  local other = vim.api.nvim_get_current_buf()
  local deleted
  T.stub(Snacks, "bufdelete", function()
    deleted = vim.api.nvim_get_current_buf()
  end)
  buffers.close_buffer()
  T.eq("git: Space b d on another file deletes it", deleted, other)
  local closed = {}
  T.stub(Snacks, "bufdelete", {
    other = function()
      table.insert(closed, "other")
    end,
    all = function()
      table.insert(closed, "all")
    end,
  })
  capture(function()
    buffers.close_buffers("other")
  end)
  T.eq(
    "git: Space b o with a review open keeps every buffer",
    { G.warned, #closed },
    { "A review is open: close it first (Space g q)", 0 }
  )
  vim.api.nvim_set_current_tabpage(review_tab)
  review.close()
  buffers.close_buffers("other")
  buffers.close_buffers("all")
  T.eq("git: Space b o / Space b D close the other / all buffers", closed, { "other", "all" })
  vim.cmd("silent! tabonly")
end)

T.done()
