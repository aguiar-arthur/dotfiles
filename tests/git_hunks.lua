local T = dofile(vim.env.DOT .. "/tests/lib.lua")
local G = loadfile(vim.env.DOT .. "/tests/git_lib.lua")(T)

local review = G.review
local settle = G.settle
local reset = G.reset
local capture = G.capture
local session = G.session
local git_repo = G.git_repo
local write = G.write
local real_review = G.real_review

T.case("git: new and deleted files in the hunk picker", function()
  reset()
  local explorer = require("dotfiles.git.explorer")
  local hunks = require("dotfiles.git.hunks")
  local dir = T.dir()
  local git = git_repo(dir)
  write(dir, { gone = "bye" })
  git("add", ".")
  git("commit", "-qm", "one")
  git("update-ref", "refs/remotes/origin/main", "HEAD")
  vim.fn.delete(dir .. "/gone")
  write(dir, { added = "plus" })
  git("add", "-A")
  git("commit", "-qm", "two")
  write(dir, { loose = "fresh", [".env"] = "TOKEN=x" })
  review.expect("origin/main...")
  local tab = real_review(dir, "origin/main...")
  local listed
  vim.wait(5000, function()
    return explorer.summary(tab):find("+3", 1, true) ~= nil
  end)
  T.eq(
    "git: the tab line counts the lines of untracked files",
    explorer.summary(tab):match("^%S+ %S+"),
    "+3 −1"
  )
  hunks.list(tab, function(found)
    listed = found
  end)
  vim.wait(5000, function()
    return listed ~= nil
  end)
  T.eq(
    "git: the hunk picker has the untracked files too",
    vim.tbl_map(function(hunk)
      return { hunk.path, hunk.line, hunk.first }
    end, listed),
    {
      { ".env", 1, "TOKEN=x" },
      { "added", 1, "plus" },
      { "gone", 1, "bye" },
      { "loose", 1, "fresh" },
    }
  )
  review.close_all()
  settle()
end)

T.done()
