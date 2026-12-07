local session = require("dotfiles.git.session")

local M = {}

M.LIMIT = 60

local loaded = {}

local function working(revisions)
  return revisions and (revisions.target == "WORKING" or revisions.target == nil)
end

function M.load(tab)
  local revisions = session.revisions(tab)
  -- why: codediff opens a review in the tab of the one it replaces, without CodeDiffClose
  if not working(revisions) then
    M.release(tab)
    return
  end
  loaded[tab] = loaded[tab] or {}
  local paths = {}
  for _, file in ipairs(session.files(tab)) do
    local path = revisions.root .. "/" .. file.path
    if vim.fn.bufexists(path) == 0 and vim.fn.filereadable(path) == 1 then
      paths[#paths + 1] = path
    end
  end
  if #paths > M.LIMIT then
    vim.notify(
      ("Errors are shown for the first %d of %d files not open"):format(M.LIMIT, #paths),
      vim.log.levels.WARN
    )
  end
  local function step(i)
    local path = paths[i]
    if not (path and loaded[tab]) or i > M.LIMIT then
      return
    end
    local buf = vim.fn.bufadd(path)
    vim.bo[buf].buflisted = false
    pcall(vim.fn.bufload, buf)
    table.insert(loaded[tab], buf)
    vim.schedule(function()
      step(i + 1)
    end)
  end
  vim.schedule(function()
    step(1)
  end)
end

function M.release(tab)
  for _, buf in ipairs(loaded[tab] or {}) do
    if
      vim.api.nvim_buf_is_valid(buf)
      and not vim.bo[buf].buflisted
      and not vim.bo[buf].modified
      and #vim.fn.win_findbuf(buf) == 0
    then
      pcall(vim.api.nvim_buf_delete, buf, { force = false })
    end
  end
  loaded[tab] = nil
end

return M
