local aligned = require("dotfiles.git.aligned")
local bars = require("dotfiles.git.bars")
local explorer = require("dotfiles.git.explorer")
local folds = require("dotfiles.git.folds")
local pending = require("dotfiles.git.pending")
local preload = require("dotfiles.git.preload")
local review = require("dotfiles.git.review")
local reviewed = require("dotfiles.git.reviewed")

local M = {}

function M.watch_diff()
  local group = vim.api.nvim_create_augroup("user_native_diff", { clear = true })
  vim.api.nvim_create_autocmd({ "DiffUpdated", "WinClosed" }, {
    group = group,
    callback = vim.schedule_wrap(aligned.refresh),
  })
end

local function label(tab)
  if not review.is(tab) then
    return nil
  end
  local summary = explorer.summary(tab)
  return review.title(tab) .. pending.summary(tab) .. (summary and "  " .. summary or "")
end

local function completed(tab)
  vim.cmd.redrawtabline()
  vim.notify("Review complete: " .. explorer.progress(tab))
  reviewed.mark(tab)
end

local function opened(tab, mode)
  review.mark(tab, mode)
  aligned.refresh()
  vim.iter(vim.api.nvim_tabpage_list_wins(tab)):each(require("dotfiles.windows").bar)
  bars.set(tab)
  explorer.restore(tab)
  preload.load(tab)
  pending.refresh(tab)
  vim.schedule(function()
    review.close_others(tab)
  end)
end

local function selected(tab, path)
  explorer.select(tab, path)
  bars.set(tab)
  pending.refresh(tab)
  vim.cmd.redrawtabline()
end

local function closed(tab)
  review.unmark(tab)
  explorer.clear(tab)
  pending.clear(tab)
  aligned.refresh()
  vim.schedule(function()
    preload.release(tab)
  end)
end

-- Codediff sets its bars again as buffers come and go, so ours go back after it.
local function keep_bars()
  local tab = vim.api.nvim_get_current_tabpage()
  if not review.is(tab) then
    return
  end
  vim.schedule(function()
    if vim.api.nvim_tabpage_is_valid(tab) then
      bars.set(tab)
    end
  end)
end

local function moved()
  if review.is() then
    folds.follow(vim.api.nvim_get_current_win())
    vim.cmd("redrawstatus!")
  end
end

local function scrolled()
  if review.is() then
    folds.align(vim.api.nvim_get_current_win(), vim.v.event)
  end
end

local function redraw_lists()
  vim.iter(review.all()):each(require("dotfiles.git.session").redraw)
end

local function refresh_pending()
  vim.iter(review.all()):each(pending.refresh)
end

function M.setup()
  require("dotfiles.tabline").set_labeler(label)
  explorer.on_complete(completed)
  local group = vim.api.nvim_create_augroup("user_review", { clear = true })
  local function on(events, callback, pattern)
    vim.api.nvim_create_autocmd(events, { group = group, pattern = pattern, callback = callback })
  end
  on("User", function(ev)
    opened(ev.data.tabpage, ev.data.mode)
  end, "CodeDiffOpen")
  on("User", function(ev)
    selected(ev.data.tabpage, ev.data.path)
  end, "CodeDiffFileSelect")
  on("User", function(ev)
    closed(ev.data.tabpage)
  end, "CodeDiffClose")
  on("User", review.close_all, "PersistenceSavePre")
  on({ "BufWinEnter", "BufEnter", "WinEnter", "FileType" }, keep_bars)
  on("CursorMoved", moved)
  on("WinScrolled", scrolled)
  -- why: a buffer being deleted resets its diagnostics under textlock, where no list can redraw
  on("DiagnosticChanged", vim.schedule_wrap(redraw_lists))
  on({ "BufWritePost", "FocusGained", "TermLeave" }, refresh_pending)
end

return M
