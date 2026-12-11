local T = dofile(vim.env.DOT .. "/tests/lib.lua")
local G = loadfile(vim.env.DOT .. "/tests/git_lib.lua")(T)

local compare = G.compare
local pr = G.pr
local review = G.review
local reviewed = G.reviewed
local new_review = G.new_review
local settle = G.settle
local reset = G.reset
local session = G.session
local git_repo = G.git_repo
local write = G.write
local real_review = G.real_review

T.case("git: Space g V, again for its commits, and Space a V", function()
  reset()
  local dir = vim.fn.resolve(T.dir())
  local git = git_repo(dir)
  write(dir, { a = "a" })
  git("add", ".")
  git("commit", "-qm", "one")
  git("update-ref", "refs/remotes/origin/main", "HEAD")
  local fork = git("rev-parse", "HEAD")
  write(dir, { a = "a2" })
  git("commit", "-qam", "two")
  local head = git("rev-parse", "HEAD")
  write(dir, { b = "b" })
  vim.cmd.edit(dir .. "/a")
  local function gV(label)
    local before = vim.api.nvim_get_current_tabpage()
    compare.origin()
    vim.wait(5000, function()
      local tab = vim.api.nvim_get_current_tabpage()
      return tab ~= before and review.label(tab) == label and #session.files(tab) > 0
    end)
    local tab = vim.api.nvim_get_current_tabpage()
    local paths = vim.tbl_map(function(file)
      return file.path
    end, session.files(tab))
    table.sort(paths)
    return tab, paths
  end
  local tab, paths = gV("origin/main...")
  T.eq("git: Space g V reviews the branch with the work not committed", paths, { "a", "b" })
  local pending = require("dotfiles.git.pending")
  vim.wait(5000, function()
    return pending.summary(tab) ~= ""
  end)
  T.eq(
    "git: and counts the commits ahead and the files not committed",
    pending.summary(tab),
    "  ↑1 ●1"
  )
  local function row(path)
    local buf = require("codediff.ui.lifecycle").get_panel(tab).view.bufnr
    return vim.iter(vim.api.nvim_buf_get_lines(buf, 0, -1, false)):find(function(line)
      return line:find(" " .. path .. " ", 1, true) ~= nil
    end) or ""
  end
  T.eq(
    "git: the list dots only what is not committed",
    { row("a"):find("●", 1, true) ~= nil, row("b"):find("●", 1, true) ~= nil },
    { false, true }
  )
  write(dir, { a = "a3" })
  vim.api.nvim_exec_autocmds("FocusGained", {})
  vim.wait(5000, function()
    return pending.has(tab, "a")
  end)
  T.eq("git: a later edit gets its dot", pending.summary(tab), "  ↑1 ●2")
  write(dir, { a = "a2" })
  local loaded = vim.fn.bufnr(dir .. "/b")
  vim.wait(2000, function()
    loaded = vim.fn.bufnr(dir .. "/b")
    return loaded > 0 and vim.api.nvim_buf_is_loaded(loaded)
  end)
  T.eq(
    "git: and loads the files not open, out of the buffer list, for their errors",
    { loaded > 0 and vim.api.nvim_buf_is_loaded(loaded), loaded > 0 and vim.bo[loaded].buflisted },
    { true, false }
  )
  local original, modified = session.windows(tab)
  require("dotfiles.toggles").apply(modified)
  T.eq(
    "git: both sides number lines from the top, also after Space u L",
    { vim.wo[original].relativenumber, vim.wo[modified].relativenumber },
    { false, false }
  )
  local committed
  committed, paths = gV("origin/main...HEAD")
  T.eq("git: Space g V again shows only the commits", paths, { "a" })
  vim.wait(5000, function()
    return pending.summary(committed) ~= ""
  end)
  T.eq("git: with no dot, only the commits ahead", pending.summary(committed), "  ↑1")
  vim.wait(2000, function()
    return not vim.api.nvim_buf_is_valid(loaded)
  end)
  T.eq(
    "git: the files it loaded go when a review of commits replaces it",
    vim.api.nvim_buf_is_valid(loaded),
    false
  )
  local _, new_side = session.windows(committed)
  local want = " new HEAD @ " .. head:sub(1, 7) .. "  hunk 1/1"
  local function new_bar()
    local options = { winid = new_side, use_winbar = true, maxwidth = 200 }
    return vim.api.nvim_eval_statusline(vim.wo[new_side].winbar, options).str
  end
  vim.wait(5000, function()
    return new_bar() == want
  end)
  T.eq("git: whose new side is HEAD", new_bar(), want)
  local _, back = gV("origin/main...")
  T.eq("git: and once more the work not committed", back, { "a", "b" })
  git("update-ref", "refs/remotes/origin/main", "HEAD")
  local old = vim.api.nvim_get_current_tabpage()
  local rebased = gV("origin/main...")
  T.eq(
    "git: after the base moved, Space g V reviews the work against it again",
    { rebased ~= old, session.revisions(rebased).base },
    { true, head }
  )
  git("update-ref", "refs/remotes/origin/main", fork)
  local git_c = "git -C " .. vim.fn.shellescape(dir)
  T.eq("git: Space a V points Claude at the branch's diff", {
    compare.prompt({ base = "origin/main", dir = dir }, ""),
    compare.prompt({ base = "origin/main", dir = dir, committed = true }, "Is it safe?"),
  }, {
    ("About this branch against origin/main (fork point %s): `%s diff %s` shows its changes, uncommitted work included.\n%s"):format(
      fork:sub(1, 7),
      git_c,
      fork:sub(1, 12),
      "Review it: point out bugs, risky changes and missing tests, each with its file and line."
    ),
    ("About this branch against origin/main (fork point %s): `%s diff %s HEAD` shows its changes, committed only.\nIs it safe?"):format(
      fork:sub(1, 7),
      git_c,
      fork:sub(1, 12)
    ),
  })
  reset()
end)

T.case("git: Space g V fetches its base", function()
  local dir = T.dir()
  local origin, work = dir .. "/origin", dir .. "/work"
  local upstream = git_repo(origin)
  write(origin, { a = "a" })
  upstream("add", ".")
  upstream("commit", "-qm", "one")
  vim.fn.system({ "git", "clone", "-q", origin, work })
  local mine = git_repo(work)
  local old = mine("rev-parse", "origin/main")
  write(origin, { b = "b" })
  upstream("add", ".")
  upstream("commit", "-qm", "two")
  local new = upstream("rev-parse", "HEAD")
  mine("pull", "-q", "--ff-only")
  mine("update-ref", "refs/remotes/origin/main", old)
  local said
  T.stub(vim, "notify", function(msg)
    said = msg
  end)
  compare.refresh_base("origin/main", work)
  vim.wait(5000, function()
    return said ~= nil
  end)
  T.eq(
    "git: a fork point that moved with the fetch says so",
    said,
    ("origin/main moved: this branch now forks from %s, not %s; Space g V again reviews against it"):format(
      new:sub(1, 7),
      old:sub(1, 7)
    )
  )
  said = nil
  compare.refresh_base("origin/main", work)
  vim.wait(1000, function()
    return said ~= nil
  end)
  T.eq("git: an up to date base says nothing", said, nil)
end)

T.case("git: what of a pull request was reviewed", function()
  reset()
  local dir = T.dir()
  local origin, work = dir .. "/o/r", dir .. "/work"
  local function at(repo_dir, ...)
    return vim.trim(vim.system({ "git", "-C", repo_dir, ... }, { text = true }):wait().stdout)
  end
  local function commit(branch, file, line)
    at(origin, "switch", "-q", branch)
    vim.fn.writefile({ line }, origin .. "/" .. file)
    at(origin, "add", file)
    at(origin, "-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "-m", line)
    return at(origin, "rev-parse", "HEAD")
  end
  local function merge_ref()
    local tree = at(origin, "merge-tree", "--write-tree", "main", "pr"):match("^%x+")
    local merge = at(origin, "commit-tree", tree, "-p", "main", "-p", "pr", "-m", "merge")
    at(origin, "update-ref", "refs/pull/7/merge", merge)
  end
  local function publish(with_merge)
    at(origin, "update-ref", "refs/pull/7/head", "pr")
    if with_merge then
      merge_ref()
    else
      at(origin, "update-ref", "-d", "refs/pull/7/merge")
    end
    at(origin, "switch", "-q", "main")
    return at(origin, "rev-parse", "pr")
  end
  local function rebase_pr(...)
    at(origin, "switch", "-q", "pr")
    local args = { "-c", "user.name=t", "-c", "user.email=t@t", "rebase", "-q", ... }
    at(origin, unpack(vim.list_extend(args, { "main" })))
  end
  vim.fn.system({ "git", "init", "-q", "-b", "main", origin })
  vim.fn.writefile({ "c" }, origin .. "/c")
  commit("main", "a", "a")
  at(origin, "switch", "-q", "-c", "pr")
  local first = commit("pr", "a", "a reviewed")
  publish()
  vim.fn.system({ "git", "clone", "-q", origin, work })
  local github
  T.stub(reviewed, "target", function(_, _, _, done)
    done(github)
  end)
  local ran, said
  local warnings = {}
  T.stub(vim.cmd, "CodeDiff", function(...)
    ran = { ... }
  end)
  T.stub(vim, "notify", function(msg, level)
    said = msg
    if level == vim.log.levels.WARN then
      warnings[#warnings + 1] = msg
    end
  end)
  local function run(fn, ...)
    ran, said, warnings = nil, nil, {}
    fn(...)
    vim.wait(5000, function()
      return ran ~= nil or (said ~= nil and not said:find("caught up", 1, true))
    end)
  end
  local function sha(name)
    return at(work, "rev-parse", "refs/pr-review/7/" .. name)
  end
  local function head()
    return at(origin, "rev-parse", "pr")
  end
  local function changed(from)
    return at(work, "diff", "--name-only", from, head())
  end
  local function open(fn, ...)
    run(fn, ...)
    return real_review(work, unpack(ran))
  end
  local function finish(tab)
    said = nil
    reviewed.mark(tab)
    vim.wait(5000, function()
      return said ~= nil
    end)
    vim.cmd("silent! tabonly")
  end

  local plain = new_review()
  reviewed.mark(plain)
  settle()
  T.eq(
    "git: a review that is not of a pull request records nothing",
    at(work, "for-each-ref", "refs/pr-review/*/reviewed"),
    ""
  )
  vim.cmd("silent! tabonly")
  github = { baseRefName = "main", headRefOid = first }
  local tab = open(reviewed.review, 7, work .. "/")
  T.eq(
    "git: Enter reviews the head against its fork point on the target branch, by commit",
    ran,
    { at(origin, "rev-parse", "main") .. "..." .. first }
  )
  T.eq(
    "git: codediff's fetch keeps its refs in its own namespace",
    at(work, "rev-parse", "refs/codediff/pull-requests/origin/7/head"),
    first
  )
  commit("pr", "b", "b")
  publish()
  run(reviewed.fetch, 7, work, nil, function() end)
  finish(tab)
  T.eq(
    "git: a complete review records the head it showed, not one fetched since",
    { sha("reviewed"), said },
    { first, "PR #7 reviewed up to " .. first:sub(1, 7) }
  )

  github = nil
  tab = open(reviewed.since, 7, work)
  T.eq(
    "git: without gh and with no merge ref, the base is the remote's default branch",
    ran,
    { first, head() }
  )
  T.eq("git: and shows only the push", changed(first), "b")
  finish(tab)

  commit("main", "c", "c from main")
  rebase_pr()
  commit("pr", "b", "b again")
  publish(true)
  github = { headRefOid = head() }
  tab = open(reviewed.since, 7, work)
  T.eq(
    "git: with a merge ref, after a rebase what was reviewed is replayed on the new base",
    ran,
    { sha("replayed"), head() }
  )
  T.eq("git: so the base's changes stay out", changed("refs/pr-review/7/replayed"), "b")
  T.eq("git: the naive diff would have shown them", changed("refs/pr-review/7/reviewed"), "b\nc")
  T.eq("git: a fresh merge ref warns of nothing", warnings, {})
  finish(tab)

  local shown = head()
  commit("pr", "e", "e")
  at(origin, "update-ref", "refs/pull/7/head", "pr")
  github = { baseRefName = "main", headRefOid = head() }
  run(reviewed.review, 7, work)
  T.eq(
    "git: a merge ref GitHub has not updated yet shows its own head, consistently",
    ran,
    { at(origin, "rev-parse", "main") .. "..." .. shown }
  )
  T.eq(
    "git: and says the last push is missing",
    warnings,
    { "PR #7: GitHub has not caught up with its last push, this shows " .. shown:sub(1, 7) }
  )
  at(origin, "reset", "-q", "--hard", "pr~1")
  publish(true)

  local before = head()
  commit("main", "d", "d from main")
  rebase_pr()
  local rebased = publish()
  github = { baseRefName = "main" }
  run(reviewed.since, 7, work)
  vim.wait(5000, function()
    return sha("reviewed") == rebased
  end)
  T.eq(
    "git: a rebase with no edit opens nothing and moves the record to the new head",
    { ran, said, sha("reviewed") },
    { nil, "Nothing new in PR #7 since " .. before:sub(1, 7), rebased }
  )
  run(reviewed.since, 7, work)
  T.eq("git: so the next C-l has nothing new", ran, nil)

  commit("main", "b", "b from main")
  rebase_pr("-X", "theirs")
  commit("pr", "a", "a last")
  publish()
  run(reviewed.since, 7, work)
  T.eq("git: a replay that conflicts falls back to the two heads", ran, { sha("reviewed"), head() })
  T.eq(
    "git: and says so",
    warnings,
    { "PR #7: what you reviewed does not apply to the new base, so the base's changes show too" }
  )

  at(origin, "branch", "release", "main~1")
  github = { baseRefName = "release" }
  run(reviewed.review, 7, work)
  T.eq(
    "git: a pull request into another branch forks from it",
    ran,
    { at(origin, "merge-base", "release", "pr") .. "..." .. head() }
  )
  github = { baseRefName = "main" }
  at(work, "remote", "rename", "origin", "upstream")
  at(work, "remote", "add", "origin", dir .. "/fork")
  run(reviewed.review, 7, work, "O/R")
  T.eq("git: it is fetched from the remote of its repository", { ran ~= nil, said }, { true, nil })
  run(reviewed.review, 7, work)
  T.eq(
    "git: else from origin, and says why it failed",
    said:find("^Could not fetch PR #7: .*'origin'") ~= nil,
    true
  )

  run(reviewed.since, 8, work)
  T.eq(
    "git: a pull request never reviewed has no since",
    { ran, said },
    { nil, "PR #8 was never reviewed to the end here" }
  )
  run(reviewed.review, 9, work, "o/r")
  T.eq(
    "git: a pull request that is not on the remote opens nothing",
    { ran, said },
    { nil, "Could not fetch PR #9: Pull request #9 was not found on remote 'upstream'" }
  )
  run(reviewed.review, 7, dir)
  T.eq(
    "git: nor does one asked outside a repository",
    { ran, said },
    { nil, "Could not fetch PR #7" }
  )
  T.stub(require("dotfiles.git.repo"), "NETWORK_TIMEOUT_MS", 50)
  T.stub(require("codediff.core.pull_request"), "fetch", function() end)
  local late
  run(reviewed.fetch, 7, work, "o/r", function(pr)
    late = pr
  end)
  T.eq(
    "git: a fetch that never answers gives up",
    { late, said },
    { nil, "Could not fetch PR #7: no answer in 0.05 s" }
  )
  review.expect(nil)
  vim.cmd("silent! tabonly")
end)

T.done()
