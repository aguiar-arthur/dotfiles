local repo = require("dotfiles.git.repo")
local reviewed = require("dotfiles.git.reviewed")

local M = {}

function M.review(picker, item)
  picker:close()
  if item and item.number then
    reviewed.review(item.number, repo.dir(), item.repo)
  end
end

function M.since(picker, item)
  if item and item.number then
    picker:close()
    reviewed.since(item.number, repo.dir(), item.repo)
  end
end

function M.menu(picker, item)
  if item then
    picker:close()
    Snacks.picker.gh_actions({ item = item })
  end
end

function M.hunks(picker, item)
  if item then
    picker:close()
    Snacks.picker.gh_diff({ pr = item.number, repo = item.repo })
  end
end

local function with_gh(callback)
  if vim.fn.executable("gh") == 1 then
    callback()
  else
    vim.notify("gh is not installed", vim.log.levels.ERROR)
  end
end

function M.comments()
  with_gh(function()
    local dir = repo.dir()
    repo.gh({ "pr", "view", "--json", "number" }, dir, function(data)
      if data and data.number then
        Snacks.picker.gh_diff({ pr = data.number, cwd = dir })
      else
        vim.notify("This branch has no pull request", vim.log.levels.WARN)
      end
    end)
  end)
end

return M
