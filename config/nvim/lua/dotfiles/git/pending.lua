local review = require("dotfiles.git.review")
local session = require("dotfiles.git.session")

local M = {}

local reviews = {}

local function git(root, args, callback)
  local command = vim.list_extend({ "git", "--no-optional-locks", "-C", root }, args)
  vim.system(
    command,
    { text = true },
    vim.schedule_wrap(function(result)
      callback(result.code == 0 and result.stdout or nil)
    end)
  )
end

local function paths(status)
  local found = {}
  for entry in (status or ""):gmatch("[^%z]+") do
    found[entry:sub(4)] = true
  end
  return found
end

local function show(tab, state)
  if not vim.api.nvim_tabpage_is_valid(tab) or vim.deep_equal(reviews[tab], state) then
    return
  end
  reviews[tab] = state
  session.redraw(tab)
  vim.cmd.redrawtabline()
end

function M.clear(tab)
  reviews[tab] = nil
end

function M.refresh(tab)
  if not (vim.api.nvim_tabpage_is_valid(tab) and review.is(tab)) then
    return
  end
  local base, committed = review.compared(tab)
  local shown = base and session.revisions(tab)
  if not (shown and shown.base and shown.base:match("^%x+$")) then
    return M.clear(tab)
  end
  local range = shown.base .. ".." .. (committed and shown.target or "HEAD")
  git(shown.root, { "rev-list", "--count", range }, function(count)
    local ahead = tonumber(vim.trim(count or ""))
    if committed then
      return show(tab, { ahead = ahead, files = {} })
    end
    local status = { "status", "--porcelain", "-z", "--no-renames", "--untracked-files=all" }
    git(shown.root, status, function(output)
      show(tab, { ahead = ahead, files = paths(output) })
    end)
  end)
end

function M.has(tab, path)
  local state = reviews[tab]
  return state ~= nil and state.files[path] == true
end

function M.summary(tab)
  local state = reviews[tab]
  if not state then
    return ""
  end
  local dirty = vim.tbl_count(state.files)
  local parts = {}
  if state.ahead and state.ahead > 0 then
    parts[#parts + 1] = "↑" .. state.ahead
  end
  if dirty > 0 then
    parts[#parts + 1] = "●" .. dirty
  end
  return #parts > 0 and "  " .. table.concat(parts, " ") or ""
end

return M
