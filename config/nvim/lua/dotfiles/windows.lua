local M = {}

local path_bar = " %f%m"
local symbol_bar = "%{%v:lua.dropbar()%}"

function M.floating(win)
  return vim.api.nvim_win_get_config(win).relative ~= ""
end

function M.file_window(win)
  return not M.floating(win) and vim.bo[vim.api.nvim_win_get_buf(win)].buftype == ""
end

function M.file_bar()
  return package.loaded["dropbar"] and symbol_bar or path_bar
end

local function ours(bar)
  return bar == path_bar or bar == symbol_bar
end

function M.wants_bar(_, win)
  return vim.api.nvim_win_is_valid(win)
    and M.file_window(win)
    and not require("dotfiles.tabs").review(vim.api.nvim_win_get_tabpage(win))
    and (vim.wo[win].winbar == "" or ours(vim.wo[win].winbar))
end

function M.bar(win)
  local tab = vim.api.nvim_win_get_tabpage(win)
  if not M.file_window(win) or require("dotfiles.tabs").review(tab) then
    if ours(vim.wo[win].winbar) then
      vim.wo[win].winbar = ""
    end
  elseif vim.wo[win].winbar == "" or ours(vim.wo[win].winbar) then
    vim.wo[win].winbar = M.file_bar()
  end
end

function M.enter(win)
  if M.file_window(win) then
    vim.wo[win].cursorline = true
  end
  M.bar(win)
end

function M.leave(win)
  if M.file_window(win) then
    vim.wo[win].cursorline = false
  end
end

function M.blank()
  local buf = vim.api.nvim_get_current_buf()
  if
    vim.bo[buf].buftype ~= ""
    or vim.bo[buf].filetype == "snacks_dashboard"
    or vim.api.nvim_buf_get_name(buf) ~= ""
    or vim.bo[buf].modified
  then
    return false
  end
  for _, other in ipairs(vim.api.nvim_list_bufs()) do
    if other ~= buf and vim.bo[other].buflisted and vim.api.nvim_buf_is_loaded(other) then
      return false
    end
  end
  return true
end

function M.welcome()
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_get_current_buf()
  if M.file_window(win) and M.blank() then
    for _, other in ipairs(vim.fn.win_findbuf(buf)) do
      if other ~= win and not M.floating(other) then
        pcall(vim.api.nvim_win_close, other, false)
      end
    end
    Snacks.dashboard({ win = win, buf = buf })
  end
end

local function auxiliary(win)
  local buf = vim.api.nvim_win_get_buf(win)
  return vim.bo[buf].buftype ~= "" and vim.bo[buf].filetype ~= "snacks_dashboard"
end

function M.quit_pre(win)
  local tab = vim.api.nvim_win_get_tabpage(win)
  if M.floating(win) or auxiliary(win) or require("dotfiles.tabs").review(tab) then
    return
  end
  local others = vim.tbl_filter(function(other)
    return other ~= win and not M.floating(other)
  end, vim.api.nvim_tabpage_list_wins(tab))
  if not vim.iter(others):all(auxiliary) then
    return
  end
  for _, tree in ipairs(Snacks.picker.get({ source = "explorer" })) do
    tree:close()
  end
  -- why: a picker closes its windows on the next loop, after :q would have left them alone
  for _, other in ipairs(others) do
    pcall(vim.api.nvim_win_close, other, true)
  end
end

M.MESSAGE_BLEND = 30

local MESSAGE_HL = {
  cmd = "NormalNC:MsgArea",
  pager = "NormalNC:MsgArea",
  msg = "NormalFloat:Normal,FloatBorder:UserMessageBorder",
}

function M.message_area(win, kind)
  local hl, extra = vim.wo[win].winhighlight, MESSAGE_HL[kind]
  if extra and not hl:find(extra, 1, true) then
    vim.wo[win].winhighlight = hl == "" and extra or hl .. "," .. extra
  end
  if kind == "msg" then
    vim.wo[win].winblend = M.MESSAGE_BLEND
  end
end

function M.setup()
  local group = vim.api.nvim_create_augroup("user_windows", { clear = true })
  vim.api.nvim_create_autocmd({ "WinEnter", "BufWinEnter", "TermOpen" }, {
    group = group,
    callback = function()
      M.enter(vim.api.nvim_get_current_win())
    end,
  })
  vim.api.nvim_create_autocmd("User", {
    group = group,
    pattern = "SnacksDashboardUpdatePost",
    callback = function()
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        local buf = vim.api.nvim_win_get_buf(win)
        if vim.bo[buf].filetype == "snacks_dashboard" and M.floating(win) then
          vim.keymap.set(
            "n",
            "q",
            "<cmd>bd<CR>",
            { buffer = buf, silent = true, nowait = true, desc = "Close the dashboard" }
          )
        end
      end
    end,
  })
  vim.api.nvim_create_autocmd("BufDelete", {
    group = group,
    callback = function()
      vim.schedule(M.welcome)
    end,
  })
  -- why: ui2's windows take the darker colors of inactive windows and floats otherwise
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = { "cmd", "pager", "msg" },
    callback = function(ev)
      M.message_area(vim.api.nvim_get_current_win(), ev.match)
    end,
  })
  vim.api.nvim_create_autocmd("QuitPre", {
    group = group,
    callback = function()
      M.quit_pre(vim.api.nvim_get_current_win())
    end,
  })
  vim.api.nvim_create_autocmd("WinLeave", {
    group = group,
    callback = function()
      M.leave(vim.api.nvim_get_current_win())
    end,
  })
end

return M
