local T = dofile(vim.env.DOT .. "/tests/lib.lua")
local G = loadfile(vim.env.DOT .. "/tests/git_lib.lua")(T)

local pr = G.pr
local review = G.review
local reviewed = G.reviewed
local tabline = G.tabline
local new_review = G.new_review
local settle = G.settle
local reset = G.reset
local capture = G.capture
local session = G.session
local git_repo = G.git_repo
local write = G.write
local real_review = G.real_review
local collapse_folders = G.collapse_folders

T.case("git: a review's label", function()
  reset()
  review.expect("working tree")
  vim.fn.histadd("cmd", "CodeDiff main...")
  local after_failed = new_review()
  T.eq(
    "git: a key whose review never opened leaves no label to the next one",
    review.label(after_failed),
    "main..."
  )
  T.eq("git: a review that is not of a pull request has none", review.pr(after_failed), nil)
  vim.fn.histadd("cmd", "CodeDiff pr 7")
  T.eq("git: a typed :CodeDiff pr is one", review.pr(new_review()), { number = 7 })
  vim.cmd("silent! tabonly")
end)

T.case("git: how much of a review was seen", function()
  reset()
  local explorer = require("dotfiles.git.explorer")
  T.eq(
    "git: a tab with no file list has no progress",
    explorer.progress(vim.api.nvim_get_current_tabpage()),
    nil
  )
  local dir = T.dir()
  local git = git_repo(dir)
  write(dir, { a = "a", b = "b", ["d/c"] = "c" })
  git("add", ".")
  git("commit", "-qm", "one")
  write(dir, { a = "a2", b = "b2", ["d/c"] = "c2" })
  git("commit", "-qam", "two")
  local tab = real_review(dir, "HEAD~1", "HEAD")
  T.eq("git: the file a review opens on is not seen until left", explorer.progress(tab), "0/3 seen")
  local opened = session.current(tab).path
  local other = vim.iter(session.files(tab)):find(function(file)
    return file.path ~= opened
  end)
  session.select(tab, other)
  session.select(tab, other)
  T.eq("git: leaving it counts it, once", explorer.progress(tab), "1/3 seen")
  T.eq(
    "git: the tab line shows it",
    vim.api
      .nvim_eval_statusline(tabline.render(), { use_tabline = true }).str
      :find("1/3 seen", 1, true) ~= nil,
    true
  )
  local next_tab = real_review(dir, "HEAD~1", "HEAD")
  vim.wait(2000, function()
    return explorer.progress(next_tab) == "1/3 seen"
  end)
  T.eq("git: closing the review forgets its tab", explorer.progress(tab), nil)
  T.eq(
    "git: the same review opened again remembers the file read",
    explorer.progress(next_tab),
    "1/3 seen"
  )
  vim.cmd("silent! tabonly")
end)

T.case("git: what a review of your branch shows", function()
  reset()
  local explorer = require("dotfiles.git.explorer")
  local dir = T.dir()
  local git = git_repo(dir)
  write(dir, { a = "a", b = "b" })
  git("add", ".")
  git("commit", "-qm", "one")
  git("update-ref", "refs/remotes/origin/main", "HEAD")
  write(dir, { a = "a2", b = "b2" })
  local fork = git("rev-parse", "HEAD")
  local function open()
    review.expect("origin/main...")
    local tab = real_review(dir, "origin/main...")
    vim.wait(5000, function()
      return #session.hunks(tab) > 0
    end)
    settle()
    return tab
  end
  local tab = open()
  local original, modified = session.windows(tab)
  local bars = require("dotfiles.git.bars")
  T.eq(
    "git: both sides have the bar",
    { vim.wo[original].winbar, vim.wo[modified].winbar },
    { bars.bar, bars.bar }
  )
  local function bar(win)
    local options = { winid = win, use_winbar = true, maxwidth = 200 }
    return vim.api.nvim_eval_statusline(vim.wo[win].winbar, options).str
  end
  T.eq(
    "git: the old side says it is the fork point, and which hunk",
    bar(original),
    " old fork point of origin/main @ " .. fork:sub(1, 7) .. "  hunk 1/1"
  )
  T.eq(
    "git: the new side says it is the working tree",
    bar(modified),
    " new working tree  hunk 1/1"
  )
  local narrow = { winid = original, use_winbar = true, maxwidth = 42 }
  T.eq(
    "git: a narrow side cuts the commit, not what the side is",
    vim.api
      .nvim_eval_statusline(vim.wo[original].winbar, narrow).str
      :find("old fork point of origin/main", 1, true) ~= nil,
    true
  )
  local first = session.current(tab).path
  local second = first == "a" and "b" or "a"
  local function row(path)
    local buf = require("codediff.ui.lifecycle").get_panel(tab).view.bufnr
    return vim.iter(vim.api.nvim_buf_get_lines(buf, 0, -1, false)):find(function(line)
      return line:find(" " .. path .. " ", 1, true) ~= nil
    end) or ""
  end
  T.eq("git: a file not read has no mark", row(first):find("✓", 1, true), nil)
  session.select(
    tab,
    vim.iter(session.files(tab)):find(function(file)
      return file.path == second
    end)
  )
  T.eq("git: a file read is checked in the list", row(first):find("✓", 1, true) ~= nil, true)
  local buf = vim.fn.bufadd(session.revisions(tab).root .. "/" .. second)
  vim.fn.bufload(buf)
  local ns = vim.api.nvim_create_namespace("test_review_errors")
  vim.diagnostic.set(ns, buf, {
    { lnum = 0, col = 0, message = "x", severity = vim.diagnostic.severity.ERROR },
  })
  vim.wait(1000, function()
    return row(second):find("✗1", 1, true) ~= nil
  end)
  T.eq("git: a file with errors shows how many", row(second):find("✗1", 1, true) ~= nil, true)
  vim.diagnostic.reset(ns, buf)

  local gone = vim.api.nvim_create_buf(false, true)
  vim.diagnostic.set(ns, gone, {
    { lnum = 0, col = 0, message = "x", severity = vim.diagnostic.severity.ERROR },
  })
  vim.api.nvim_buf_attach(gone, false, {
    on_detach = function()
      vim.diagnostic.reset(ns, gone)
    end,
  })
  vim.v.errmsg = ""
  vim.api.nvim_buf_delete(gone, { force = true })
  settle()
  T.eq("git: diagnostics reset by a buffer being deleted raise nothing", vim.v.errmsg, "")

  review.close_all()
  settle()
  tab = open()
  vim.wait(2000, function()
    return explorer.progress(tab) == "1/2 seen"
  end)
  T.eq("git: reopened, the file read is still read", explorer.progress(tab), "1/2 seen")
  review.close_all()
  settle()
  write(dir, { [first] = "changed again" })
  tab = open()
  settle()
  vim.wait(500, function()
    return false
  end)
  T.eq("git: until its diff changes", explorer.progress(tab), "0/2 seen")
  review.close_all()
  settle()
end)

T.case("git: folds, scope, totals, hiding and the hunk picker", function()
  reset()
  local explorer = require("dotfiles.git.explorer")
  local hunks = require("dotfiles.git.hunks")
  local dir = T.dir()
  local git = git_repo(dir)
  local lines = { "local function parse()" }
  for i = 2, 29 do
    lines[i] = ("  local v%d = %d"):format(i, i)
  end
  lines[30] = "end"
  vim.fn.writefile(lines, dir .. "/r.lua")
  write(dir, { b = "b" })
  git("add", ".")
  git("commit", "-qm", "one")
  git("update-ref", "refs/remotes/origin/main", "HEAD")
  lines[15] = "  local v15 = 150"
  vim.fn.writefile(lines, dir .. "/r.lua")
  write(dir, { b = "b2" })
  review.expect("origin/main...")
  local tab = real_review(dir, "origin/main...")
  local file = function(path)
    return vim.iter(session.files(tab)):find(function(found)
      return found.path == path
    end)
  end
  T.eq(
    "git: the tab line totals the review",
    explorer.summary(tab),
    "+2 −2  ▱▱▱▱▱ 0/2 seen"
  )
  if session.current(tab).path ~= "r.lua" then
    session.select(tab, file("r.lua"))
  end
  local _, modified = session.windows(tab)
  vim.wait(5000, function()
    local side = session.side(vim.api.nvim_win_get_buf(modified), tab)
    return side
      and side.path == "r.lua"
      and vim.api.nvim_win_call(modified, function()
          return vim.fn.foldclosed(1)
        end)
        ~= -1
  end)
  T.eq(
    "git: unchanged code is folded into one quiet line",
    vim.api.nvim_win_call(modified, function()
      return vim.fn.foldtextresult(1)
    end),
    "  ··· 11 unchanged lines ···"
  )
  local original = session.windows(tab)
  vim.api.nvim_set_current_win(modified)
  vim.api.nvim_win_set_cursor(modified, { 1, 0 })
  vim.cmd("normal! zv")
  vim.api.nvim_exec_autocmds("CursorMoved", {})
  T.eq(
    "git: a fold opened on one side by moving into it opens on the other",
    vim.api.nvim_win_call(original, function()
      return { vim.fn.foldclosed(1), vim.fn.line(".") }
    end),
    { -1, 1 }
  )
  vim.api.nvim_win_call(original, function()
    vim.fn.winrestview({ topline = 12, lnum = 20 })
  end)
  require("dotfiles.git.folds").align(modified, { [tostring(original)] = { topline = 11 } })
  T.eq(
    "git: a side that scrolls alone, as codediff's zo makes it, comes back beside the other",
    vim.api.nvim_win_call(original, function()
      return { vim.fn.line("w0"), vim.fn.line(".") }
    end),
    { 1, 1 }
  )
  vim.api.nvim_win_call(modified, function()
    vim.cmd("normal! zx")
  end)
  vim.api.nvim_win_call(original, function()
    vim.cmd("normal! zx")
  end)
  vim.api.nvim_win_set_cursor(modified, { 15, 0 })
  settle()
  T.eq(
    "git: the bar names the function around the cursor",
    vim.api.nvim_eval_statusline(vim.wo[modified].winbar, {
      winid = modified,
      use_winbar = true,
      maxwidth = 200,
    }).str,
    " new working tree · parse  hunk 1/1"
  )
  T.eq(
    "git: the hunk under the cursor, as a question for Claude",
    hunks.prompt(tab, modified),
    table.concat({
      "About this change in r.lua (parse), from the review origin/main...:",
      "```diff",
      "-  local v15 = 15",
      "+  local v15 = 150",
      "```",
      "Explain this change and point out anything wrong with it.",
    }, "\n")
  )
  local asked
  T.stub(require("dotfiles.claude"), "send", function(prompt)
    asked = prompt
  end)
  T.stub(vim.ui, "input", function(_, done)
    done("is 150 right?")
  end)
  hunks.ask()
  T.eq(
    "git: Space a h sends it with your question",
    vim.endswith(asked or "", "\nis 150 right?"),
    true
  )
  vim.api.nvim_win_set_cursor(modified, { 1, 0 })
  capture(function()
    hunks.ask()
  end)
  T.eq("git: off a hunk it says so", G.warned, "The cursor is on no hunk of a review")
  vim.api.nvim_win_set_cursor(modified, { 15, 0 })

  local listed
  hunks.list(tab, function(found)
    listed = found
  end)
  vim.wait(5000, function()
    return listed ~= nil
  end)
  T.eq(
    "git: every hunk of the review, where it starts and in which function",
    vim.tbl_map(function(hunk)
      return { hunk.path, hunk.line, hunk.side, hunk.scope, hunk.first }
    end, listed),
    {
      { "b", 1, "original", "", "b" },
      { "r.lua", 15, "original", "local function parse()", "local v15 = 15" },
    }
  )
  local alone = hunks.parse(table.concat({
    "diff --git a/x.lua b/x.lua",
    "--- a/x.lua",
    "+++ b/x.lua",
    "@@ -10,3 +10,3 @@ function M.get()",
    " local x = 1",
    "-  return a",
    "+  return b",
  }, "\n"))
  T.eq(
    "git: a first change keeps the function git names, not a line above it",
    alone[1].scope,
    "function M.get()"
  )
  local near = hunks.parse(table.concat({
    "diff --git a/x.lua b/x.lua",
    "--- a/x.lua",
    "+++ b/x.lua",
    "@@ -1,5 +1,5 @@",
    "-local a = 1",
    "+local a = 2",
    " ",
    " function M.get()",
    "-  return a",
    "+  return b",
    " end",
  }, "\n"))
  T.eq(
    "git: two changes git joins in one block are two hunks, each in its function",
    vim.tbl_map(function(hunk)
      return { hunk.line, hunk.scope, hunk.lines }
    end, near),
    {
      {
        1,
        "",
        { "@@ -1,3 +1,3 @@ ", "-local a = 1", "+local a = 2", " ", " function M.get()" },
      },
      {
        4,
        "function M.get()",
        {
          "@@ -2,4 +2,4 @@ function M.get()",
          " ",
          " function M.get()",
          "-  return a",
          "+  return b",
          " end",
        },
      },
    }
  )
  local opened
  T.stub(Snacks.picker, "pick", function(opts)
    opened = opts
  end)
  hunks.pick()
  vim.wait(5000, function()
    return opened ~= nil
  end)
  T.eq("git: Space g H lists them with a diff preview", {
    #opened.items,
    opened.items[2].preview.ft,
  }, { 2, "diff" })
  opened.confirm({ close = function() end }, opened.items[1])
  vim.wait(5000, function()
    return session.current(tab).path == "b" and vim.api.nvim_win_get_cursor(0)[1] == 1
  end)
  T.eq(
    "git: and Enter opens the file at the hunk",
    { session.current(tab).path, vim.api.nvim_win_get_cursor(0)[1] },
    { "b", 1 }
  )

  session.select(tab, file("r.lua"))
  T.eq("git: both files were left, so read", explorer.progress(tab), "2/2 seen")
  capture(function()
    explorer.toggle_read()
  end)
  T.eq("git: Space g x hides the files read and says so", {
    G.warned,
    vim.tbl_map(function(found)
      return found.path
    end, session.files(tab)),
  }, { "Hiding the 1 files read", { "r.lua" } })
  T.eq("git: hidden files still count", explorer.summary(tab), "+2 −2  ▰▰▰▰▰ 2/2 seen")
  capture(function()
    explorer.toggle_read()
  end)
  T.eq("git: and shows them again", { G.warned, #session.files(tab) }, { "Showing every file", 2 })
  explorer.toggle_read()
  review.close_all()
  settle()
  T.eq(
    "git: closing a review that hid files gives codediff its filter back",
    require("codediff.config").options.explorer.file_filter.ignore[1],
    ".git/**"
  )
  T.eq("git: a hunk after a file without a final newline is still read", #hunks.parse(table.concat({
    "diff --git a/x b/x",
    "--- a/x",
    "+++ b/x",
    "@@ -1 +1 @@",
    "-a",
    "\\ No newline at end of file",
    "+b",
  }, "\n")), 1)
end)

T.case("git: a review of one new file", function()
  reset()
  local dir = T.dir()
  local git = git_repo(dir)
  git("commit", "-q", "--allow-empty", "-m", "one")
  git("update-ref", "refs/remotes/origin/main", "HEAD")
  write(dir, { new = "one" })
  review.expect("origin/main...")
  local tab = real_review(dir, "origin/main...")
  local pending = require("dotfiles.git.pending")
  local function side()
    return vim.iter(vim.api.nvim_tabpage_list_wins(tab)):find(function(win)
      return vim.fn.fnamemodify(vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win)), ":t")
        == "new"
    end)
  end
  vim.wait(5000, function()
    return side() ~= nil and pending.summary(tab) ~= ""
  end)
  settle()
  T.eq(
    "git: its one side has the bar and absolute numbers",
    { vim.wo[side()].winbar, vim.wo[side()].relativenumber },
    { require("dotfiles.git.bars").bar, false }
  )
  T.eq("git: no commit ahead is not counted", pending.summary(tab), "  ●1")
  review.close_all()
  settle()
end)

T.case("git: what we read of codediff's own modules", function()
  reset()
  T.eq(
    "git: codediff's pull request fetch is still there",
    type(require("codediff.core.pull_request").fetch),
    "function"
  )
  local dir = T.dir()
  local git = git_repo(dir)
  write(dir, { a = "a", ["d/c"] = "c" })
  git("add", ".")
  git("commit", "-qm", "one")
  write(dir, { a = "a2", ["d/c"] = "c2" })
  git("commit", "-qam", "two")
  git("remote", "add", "origin", "git@github.com:o/r.git")
  local tab = real_review(dir, "HEAD~1", "HEAD")
  local old, new = git("rev-parse", "HEAD~1"), git("rev-parse", "HEAD")
  local revisions = session.revisions(tab)
  T.eq(
    "git: the revisions and repository a review shows",
    { revisions.root, revisions.base, revisions.target },
    { git("rev-parse", "--show-toplevel"), old, new }
  )
  collapse_folders(tab)
  local paths = vim.tbl_map(function(file)
    return file.path
  end, session.files(tab))
  table.sort(paths)
  T.eq("git: every file of the list, also in a collapsed folder", paths, { "a", "d/c" })
  local other = vim.iter(session.files(tab)):find(function(file)
    return file.path ~= session.current(tab).path
  end)
  session.select(tab, other)
  T.eq("git: selecting a file", session.current(tab).path, other.path)
  local original_win = require("codediff.ui.lifecycle").get_windows(tab)
  vim.wait(5000, function()
    local side = session.side(vim.api.nvim_win_get_buf(original_win))
    return side and side.path == other.path
  end)
  vim.api.nvim_set_current_win(original_win)
  T.eq("git: the side under the cursor", session.side(vim.api.nvim_get_current_buf()), {
    root = revisions.root,
    path = other.path,
    revision = old,
  })
  local url
  T.stub(vim.ui, "open", function(opened)
    url = opened
  end)
  require("dotfiles.git.view").browse()
  T.eq(
    "git: Space g O on a side opens that commit's file at the line",
    url,
    ("https://github.com/o/r/blob/%s/%s#L1-L1"):format(old, other.path)
  )
  vim.cmd("silent! tabonly")
end)

T.case("git: the next file not seen and a complete review", function()
  reset()
  local explorer = require("dotfiles.git.explorer")
  local dir = T.dir()
  local git = git_repo(dir)
  write(dir, { a = "a", b = "b", ["d/c"] = "c" })
  git("add", ".")
  git("commit", "-qm", "one")
  write(dir, { a = "a2", b = "b2" })
  git("add", ".")
  write(dir, { a = "a3", b = "b3", ["d/c"] = "c2" })
  local tab = real_review(dir)
  collapse_folders(tab)
  local marked
  T.stub(reviewed, "mark", function(t)
    marked = t
  end)
  local visited = { session.current(tab).path }
  for _, seen in ipairs({ "1/3 seen", "2/3 seen" }) do
    explorer.next_unseen()
    visited[#visited + 1] = session.current(tab).path
    T.eq("git: ]u counts the file it leaves", explorer.progress(tab), seen)
  end
  table.sort(visited)
  T.eq(
    "git: and lands on files not seen, past the second group and into a collapsed folder",
    visited,
    { "a", "b", "d/c" }
  )
  T.eq("git: the review is not complete while its last file is open", marked, nil)
  capture(function()
    explorer.next_unseen()
  end)
  T.eq("git: ]u on the last file completes the review", G.warned, "Review complete: 3/3 seen")
  T.eq("git: and records the review's tab", marked, tab)
  capture(function()
    explorer.next_unseen()
  end)
  T.eq("git: with every file seen ]u says so", G.warned, "Every file of this review was seen")
  review.close_all()
  settle()
  capture(function()
    explorer.next_unseen()
  end)
  T.eq("git: outside a review ]u says so", G.warned, "Not in a review with a file list")
end)

T.done()
