local M = {}

local path_bar = " %f%m"

local function plain(win)
  return vim.api.nvim_win_get_config(win).relative == ""
    and vim.bo[vim.api.nvim_win_get_buf(win)].buftype == ""
end

local function floating(win)
  return vim.api.nvim_win_get_config(win).relative ~= ""
end

function M.bar(win)
  local tab = vim.api.nvim_win_get_tabpage(win)
  if not plain(win) or require("dotfiles.tabs").review(tab) then
    if vim.wo[win].winbar == path_bar then
      vim.wo[win].winbar = ""
    end
  elseif vim.wo[win].winbar == "" then
    vim.wo[win].winbar = path_bar
  end
end

function M.enter(win)
  if plain(win) then
    vim.wo[win].cursorline = true
  end
  M.bar(win)
end

function M.leave(win)
  if plain(win) then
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
  if plain(win) and M.blank() then
    for _, other in ipairs(vim.fn.win_findbuf(buf)) do
      if other ~= win and not floating(other) then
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
  if floating(win) or auxiliary(win) or require("dotfiles.tabs").review(tab) then
    return
  end
  local others = vim.tbl_filter(function(other)
    return other ~= win and not floating(other)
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
        if vim.bo[buf].filetype == "snacks_dashboard" and floating(win) then
          vim.keymap.set("n", "q", "<cmd>bd<CR>", { buffer = buf, silent = true, nowait = true })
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
