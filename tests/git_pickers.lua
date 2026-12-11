local T = dofile(vim.env.DOT .. "/tests/lib.lua")
local G = loadfile(vim.env.DOT .. "/tests/git_lib.lua")(T)

local compare = G.compare
local log_actions = G.log_actions
local pr = G.pr
local review = G.review
local reviewed = G.reviewed

T.case("git: Enter in the log pickers", function()
  local log = T.dir()
  local function lg(...)
    return vim.trim(vim.system({ "git", "-C", log, ... }, { text = true }):wait().stdout)
  end
  lg("init", "-q")
  lg("-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "--allow-empty", "-m", "one")
  local root_commit = lg("rev-parse", "HEAD")
  lg("-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "--allow-empty", "-m", "two")
  local head = lg("rev-parse", "HEAD")
  local closed, reviewed
  T.stub(vim.cmd, "CodeDiff", function(...)
    reviewed = { ... }
  end)
  local chosen = {}
  local log_picker = {
    close = function()
      closed = true
    end,
    selected = function()
      return chosen
    end,
  }
  log_actions.commit(log_picker, { commit = head, cwd = log })
  T.eq(
    "git: Enter in a log picker reviews the commit against its parent",
    { closed, reviewed },
    { true, { root_commit, head } }
  )
  log_actions.commit(log_picker, { commit = root_commit, cwd = log })
  T.eq(
    "git: the first commit against the empty tree",
    reviewed,
    { "4b825dc642cb6eb9a060e54bf8d69288fbee4904", root_commit }
  )
  chosen = { { commit = head, idx = 1 }, { commit = root_commit, idx = 2 } }
  log_actions.commit(log_picker, { commit = head, cwd = log })
  T.eq("git: two selected commits compare, the older first", reviewed, { root_commit, head })
  chosen = {}
  log_actions.worktree(log_picker, { commit = head })
  T.eq("git: C-e in a log picker compares it with the working tree", reviewed, { head })
  for _, source in ipairs({ "git_log", "git_log_file", "git_log_line" }) do
    T.eq(
      "git: " .. source .. " never checks a commit out",
      type(require("snacks.picker.config").get({ source = source }).confirm),
      "function"
    )
  end
end)

T.case("git: comparing with a branch or a pull request", function()
  local ran, closed
  T.stub(vim.cmd, "CodeDiff", function(...)
    ran = { ... }
  end)
  local picker = {
    close = function()
      closed = true
    end,
  }
  compare.branch(picker, { branch = "main" })
  T.eq("git: Enter compares with the branch's fork point", { closed, ran }, { true, { "main..." } })
  compare.branch(picker, { commit = "abc" })
  T.eq("git: a detached item by its commit", ran, { "abc..." })
  compare.file(picker, { branch = "main" })
  T.eq("git: this file against a branch", ran, { "file", "main" })
  local picked
  T.stub(require("dotfiles.git.reviewed"), "review", function(number)
    picked = number
  end)
  pr.review(picker, { number = 42 })
  T.eq("git: a picked pull request", picked, 42)
  ran = nil
  compare.branch(picker, nil)
  compare.file(picker, nil)
  pr.review(picker, nil)
  T.eq("git: no item compares nothing", ran, nil)
  review.expect(nil)
end)

T.case("git: the pull request picker keys", function()
  local closed = 0
  local picker = {
    close = function()
      closed = closed + 1
    end,
  }
  local opened = {}
  T.stub(Snacks.picker, "gh_diff", function(opts)
    opened.diff = opts
  end)
  T.stub(Snacks.picker, "gh_actions", function(opts)
    opened.menu = opts
  end)
  pr.hunks(picker, nil)
  pr.menu(picker, nil)
  T.eq("git: an empty list does nothing", { closed, opened.diff, opened.menu }, { 0, nil, nil })
  local item = { number = 7, repo = "o/r" }
  pr.hunks(picker, item)
  T.eq("git: C-o opens its hunks and comments", opened.diff, { pr = 7, repo = "o/r" })
  pr.menu(picker, item)
  T.eq("git: C-e opens its actions", opened.menu, { item = item })
  local since
  T.stub(require("dotfiles.git.reviewed"), "since", function(number)
    since = number
  end)
  pr.since(picker, nil)
  T.eq("git: C-l on an empty list does nothing", { since, closed }, { nil, 2 })
  pr.since(picker, item)
  T.eq("git: C-l reviews what changed since the last review", since, 7)
  T.eq("git: and each closes the list", closed, 3)
end)

T.case("git: this branch's pull request", function()
  local said
  T.stub(vim, "notify", function(msg)
    said = msg
  end)
  T.stub(vim.fn, "executable", function()
    return 0
  end)
  pr.comments()
  T.eq("git: no gh says so", said, "gh is not installed")
  T.stub(vim.fn, "executable", function()
    return 1
  end)
  local answer
  T.stub(vim, "system", function(_, _, done)
    done(answer)
  end)
  local opened
  T.stub(Snacks.picker, "gh_diff", function(opts)
    opened = opts
  end)
  answer = { code = 1, stdout = "" }
  pr.comments()
  vim.wait(200, function()
    return said == "This branch has no pull request"
  end)
  T.eq("git: no pull request says so", said, "This branch has no pull request")
  answer = { code = 0, stdout = '{"number":9}' }
  pr.comments()
  vim.wait(200, function()
    return opened ~= nil
  end)
  T.eq("git: its number opens the hunks and comments", opened and opened.pr, 9)
end)

T.case("git: a remote's web address", function()
  local web_url = require("dotfiles.git.view").web_url
  for _, remote in ipairs({
    "git@github.com:o/r.git",
    "ssh://git@github.com:22/o/r.git",
    "https://user@github.com/o/r.git",
    "https://github.com/o/r",
  }) do
    T.eq("git: " .. remote .. " on the web", web_url(remote), "https://github.com/o/r")
  end
end)

T.case("git: the picker keys reach Snacks", function()
  local function key(source, lhs)
    return require("snacks.picker.config").get({ source = source }).win.input.keys[lhs]
  end
  local both = { "n", "i" }
  T.eq("git: C-e, C-o and C-l in the pull request picker, C-e in the log pickers", {
    key("gh_pr", "<C-E>"),
    key("gh_pr", "<C-O>"),
    key("gh_pr", "<C-L>"),
    key("git_log_file", "<C-E>"),
  }, {
    { "pr_menu", mode = both },
    { "pr_hunks", mode = both },
    { "pr_since", mode = both },
    { "review_worktree", mode = both },
  })
  local queue = vim.iter(T.config("plugins/git.lua")[1].keys):find(function(k)
    return k[1] == "<leader>gn"
  end)
  local opened
  T.stub(Snacks.picker, "gh_pr", function(opts)
    opened = opts
  end)
  queue[2]()
  T.eq(
    "git: Space g n lists the pull requests waiting on my review",
    opened.search,
    "review-requested:@me"
  )
  T.eq(
    "git: the status picker uses the tall layout",
    require("snacks.picker.config").get({ source = "git_status" }).layout.layout.height,
    0.9
  )
end)

T.case("git: a branch picker leaves the current branch out", function()
  T.eq("git: the current branch goes", compare.not_current({ current = true }), false)
  T.eq("git: the others stay", compare.not_current({ branch = "x" }), nil)
end)

T.case("git: the base branch for the compare keys", function()
  vim.cmd("enew")
  local dir = T.dir()
  vim.fn.system(
    ("cd %s && git init -q -b main origin && cd origin && git -c user.name=t -c user.email=t@t "):format(
      dir
    ) .. "commit -q --allow-empty -m x && cd .. && git clone -q origin work 2>/dev/null"
  )
  vim.fn.chdir(dir .. "/work")
  local ran
  T.stub(vim.cmd, "CodeDiff", function(...)
    ran = { ... }
  end)
  compare.commits()
  T.eq("git: the branch commit by commit", ran, { "history", "origin/main..HEAD" })
  local gitsigns = require("gitsigns")
  local base, reset_base
  T.stub(gitsigns, "change_base", function(rev, global)
    base = { rev, global }
  end)
  T.stub(gitsigns, "reset_base", function(global)
    reset_base = global
  end)
  T.stub(vim, "notify", function() end)
  compare.toggle_marks()
  local fork = vim.trim(vim.fn.system({ "git", "merge-base", "origin/main", "HEAD" }))
  T.eq("git: the marks against the fork point", base, { fork, true })
  compare.toggle_marks()
  T.eq("git: and back", reset_base, true)
  review.expect(nil)
end)

T.case("git: the review base branch", function()
  vim.cmd("enew")
  local base
  T.stub(vim.cmd, "CodeDiff", function(...)
    base = select(select("#", ...), ...)
  end)
  local function repo(branch, keep_head)
    local dir = T.dir()
    local sh = (
      "cd %s && git init -q -b %s origin && cd origin && git -c user.name=t -c user.email=t@t "
      .. "commit -q --allow-empty -m x && cd .. && git clone -q origin work 2>/dev/null"
    ):format(dir, branch)
    vim.fn.system(sh)
    if not keep_head then
      vim.fn.system({ "git", "-C", dir .. "/work", "remote", "set-head", "origin", "-d" })
    end
    vim.fn.chdir(dir .. "/work")
    base = nil
    compare.origin()
  end
  repo("trunk", true)
  T.eq("git: origin/HEAD comes first", base, "origin/trunk...")
  repo("main", false)
  T.eq("git: then origin/main", base, "origin/main...")
  repo("master", false)
  T.eq("git: then origin/master", base, "origin/master...")
  repo("main", false)
  vim.cmd("edit " .. vim.fn.getcwd() .. "/f.txt")
  vim.fn.chdir(T.dir())
  base = nil
  compare.origin()
  T.eq("git: the base comes from the file's repository", base, "origin/main...")
  vim.cmd("enew")
  local said
  T.stub(vim, "notify", function(msg)
    said = msg
  end)
  repo("trunk", false)
  T.eq(
    "git: no base branch says so",
    base == nil and said,
    "No origin/HEAD, origin/main or origin/master"
  )
end)

T.done()
