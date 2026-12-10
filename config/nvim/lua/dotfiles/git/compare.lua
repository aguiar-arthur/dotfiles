local repo = require("dotfiles.git.repo")
local review = require("dotfiles.git.review")
local session = require("dotfiles.git.session")

local M = {}

local NETWORK_TIMEOUT_MS = 15000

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
  local before = remote and repo.run("-C", dir, "merge-base", base, "HEAD")
  if not before then
    return
  end
  vim.system(
    { "git", "-C", dir, "fetch", "--quiet", "--no-tags", remote, branch },
    { text = true, timeout = NETWORK_TIMEOUT_MS },
    vim.schedule_wrap(function(result)
      local after = result.code == 0 and repo.run("-C", dir, "merge-base", base, "HEAD")
      if after and after ~= before then
        vim.notify(
          ("%s moved: this branch now forks from %s, not %s; Space g V again reviews against it"):format(
            base,
            after:sub(1, 7),
            before:sub(1, 7)
          ),
          vim.log.levels.WARN
        )
      end
    end)
  )
end

local BRANCH_QUESTION =
  "Review it: point out bugs, risky changes and missing tests, each with its file and line."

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
    committed = review.is(here) and review.label(here) == base .. "...HEAD",
    working = review.is(here) and review.label(here) == base .. "...",
  }
end

local function moved(this)
  local shown = session.revisions(vim.api.nvim_get_current_tabpage())
  local fork = repo.run("-C", this.dir, "merge-base", this.base, "HEAD")
  return shown ~= nil and fork ~= nil and shown.base ~= fork
end

function M.origin()
  local this = branch()
  if not this then
    return
  end
  if this.working and not moved(this) then
    local fork = repo.run("-C", this.dir, "merge-base", this.base, "HEAD")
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

function M.prompt(this, question)
  local fork = repo.run("-C", this.dir, "merge-base", this.base, "HEAD")
  local root = repo.run("-C", this.dir, "rev-parse", "--show-toplevel")
  if not (fork and root) then
    return nil
  end
  local git = vim.fs.normalize(root) == vim.fs.normalize(vim.fn.getcwd()) and "git"
    or "git -C " .. vim.fn.shellescape(root)
  local diff = ("%s diff %s%s"):format(git, fork:sub(1, 12), this.committed and " HEAD" or "")
  return ("About this branch against %s (fork point %s): `%s` shows its changes%s.\n%s"):format(
    this.base,
    fork:sub(1, 7),
    diff,
    this.committed and ", committed only" or ", uncommitted work included",
    question and vim.trim(question) ~= "" and question or BRANCH_QUESTION
  )
end

function M.ask()
  local this = branch()
  if not this then
    return
  end
  vim.ui.input({ prompt = "Ask Claude about this branch: " }, function(question)
    local prompt = question and M.prompt(this, question)
    if prompt then
      require("dotfiles.claude").send(prompt)
    end
  end)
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
  local fork = base and repo.run("-C", dir, "merge-base", base, "HEAD")
  if fork then
    marks_base = base
    gitsigns.change_base(fork, true)
    vim.notify("Git marks: against " .. base)
  end
end

return M
