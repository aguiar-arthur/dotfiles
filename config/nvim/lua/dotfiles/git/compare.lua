local repo = require("dotfiles.git.repo")
local review = require("dotfiles.git.review")
local session = require("dotfiles.git.session")

local M = {}

local marks_base

local function revision(item)
  return item and (item.branch or item.commit)
end

function M.not_current(item)
  if item.current then
    return false
  end
end

function M.branch(picker, item)
  picker:close()
  local rev = revision(item)
  if rev then
    review.expect(rev .. "...")
    vim.cmd.CodeDiff(rev .. "...")
  end
end

function M.file(picker, item)
  picker:close()
  local rev = revision(item)
  if rev then
    review.expect("this file vs " .. rev)
    vim.cmd.CodeDiff("file", rev)
  end
end

function M.refresh_base(base, dir)
  local remote, branch = base:match("^([^/]+)/(.+)$")
  local before = remote and repo.fork(dir, base)
  if not before then
    return
  end
  vim.system(
    { "git", "-C", dir, "fetch", "--quiet", "--no-tags", remote, branch },
    { text = true, timeout = repo.NETWORK_TIMEOUT_MS },
    vim.schedule_wrap(function(result)
      local after = result.code == 0 and repo.fork(dir, base)
      if after and after ~= before then
        vim.notify(
          ("%s moved: this branch now forks from %s, not %s; Space g V again reviews against it"):format(
            base,
            repo.short(after),
            repo.short(before)
          ),
          vim.log.levels.WARN
        )
      end
    end)
  )
end

local function branch()
  local here = vim.api.nvim_get_current_tabpage()
  local shown = review.is(here) and session.revisions(here)
  local base, dir = repo.base(shown and shown.root or nil)
  if not base then
    return nil
  end
  return {
    base = base,
    dir = dir,
    working = review.is(here) and review.label(here) == base .. "...",
  }
end

local function moved(this)
  local shown = session.revisions(vim.api.nvim_get_current_tabpage())
  local fork = repo.fork(this.dir, this.base)
  return shown ~= nil and fork ~= nil and shown.base ~= fork
end

function M.origin()
  local this = branch()
  if not this then
    return
  end
  if this.working and not moved(this) then
    local fork = repo.fork(this.dir, this.base)
    local head = repo.run("-C", this.dir, "rev-parse", "HEAD")
    if fork and head then
      review.expect(this.base .. "...HEAD")
      vim.cmd.CodeDiff("-C", this.dir, fork, head)
    end
  else
    review.expect(this.base .. "...")
    -- why: a review's buffers are codediff's, which reads the working directory's repo
    vim.cmd.CodeDiff("-C", this.dir, this.base .. "...")
  end
  M.refresh_base(this.base, this.dir)
end

function M.commits()
  local base = repo.base()
  if base then
    review.expect(base .. "..HEAD, by commit")
    vim.cmd.CodeDiff("history", base .. "..HEAD")
  end
end

function M.toggle_marks()
  local gitsigns = require("gitsigns")
  if marks_base then
    marks_base = nil
    gitsigns.reset_base(true)
    vim.notify("Git marks: against the index")
    return
  end
  local base, dir = repo.base()
  local fork = base and repo.fork(dir, base)
  if fork then
    marks_base = base
    gitsigns.change_base(fork, true)
    vim.notify("Git marks: against " .. base)
  end
end

return M
