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

T.case("git: new and deleted files in the hunk picker and for Claude", function()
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
  local function open(path)
    hunks.jump(
      tab,
      vim.iter(listed):find(function(hunk)
        return hunk.path == path
      end)
    )
    local win
    vim.wait(5000, function()
      win = vim.iter(vim.api.nvim_tabpage_list_wins(tab)):find(function(found)
        local side = session.side(vim.api.nvim_win_get_buf(found), tab)
        return side ~= nil and side.path == path
      end)
      -- why: a side that is not on disk is shown empty until git hands its text over
      local lines = win and vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), 0, -1, false)
      return lines ~= nil and table.concat(lines) ~= ""
    end)
    settle()
    vim.api.nvim_set_current_win(win)
    return win
  end
  local function sent(path)
    return (hunks.prompt(tab, open(path)) or ""):match("```diff\n(.-)\n```")
  end
  T.eq(
    "git: a new or deleted file is one hunk for Claude",
    { sent("loose"), sent("added"), sent("gone") },
    { "+fresh", "+plus", "-bye" }
  )
  local asked
  T.stub(require("dotfiles.claude"), "send", function(prompt)
    asked = prompt
  end)
  T.stub(vim.ui, "input", function(_, done)
    done("why?")
  end)
  open(".env")
  capture(hunks.ask)
  T.eq(
    "git: a new file of secrets stays here too",
    { asked, G.warned },
    { nil, "Not sent to Claude: .env looks like a file of secrets" }
  )
  review.close_all()
  settle()
end)

T.case("git: Space a h never sends a file of secrets", function()
  reset()
  local hunks = require("dotfiles.git.hunks")
  local dir = T.dir()
  local git = git_repo(dir)
  write(dir, { [".env"] = "TOKEN=old" })
  git("add", ".")
  git("commit", "-qm", "one")
  write(dir, { [".env"] = "TOKEN=new" })
  local tab = real_review(dir, "HEAD")
  local _, modified = session.windows(tab)
  vim.wait(5000, function()
    return #session.hunks(tab) > 0
  end)
  vim.api.nvim_set_current_win(modified)
  vim.api.nvim_win_set_cursor(modified, { 1, 0 })
  local asked
  T.stub(require("dotfiles.claude"), "send", function(prompt)
    asked = prompt
  end)
  T.stub(vim.ui, "input", function(_, done)
    done("why?")
  end)
  capture(function()
    hunks.ask()
  end)
  T.eq(
    "git: the hunk of a .env stays here, and it says so",
    { asked, G.warned },
    { nil, "Not sent to Claude: .env looks like a file of secrets" }
  )
  review.close_all()
  settle()
end)

T.done()
