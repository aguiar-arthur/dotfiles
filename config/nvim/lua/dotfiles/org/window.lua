local M = {}

local function fit(win)
  local lines = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(win))
  local height = math.min(math.max(lines + 1, 20), vim.o.lines - 6)
  local config = vim.api.nvim_win_get_config(win)
  config.height = height
  config.row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1)
  vim.api.nvim_win_set_config(win, config)
end

function M.open(name)
  local agenda = name == "orgagenda"
  local width = math.min(92, vim.o.columns - 6)
  local height = math.min(agenda and 32 or 16, vim.o.lines - 6)
  local win = vim.api.nvim_open_win(vim.fn.bufadd(name), true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2) - 1,
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    title = agenda and " Agenda " or " Capture ",
    title_pos = "center",
  })
  vim.wo[0][0].cursorline = agenda
  vim.wo[0][0].foldcolumn = "1"
  if agenda then
    -- why: orgmode draws into the window after this returns
    vim.schedule(function()
      if vim.api.nvim_win_is_valid(win) then
        fit(win)
      end
    end)
  end
end

-- why: orgmode opens an item in the agenda's own window, or splits it, which a float cannot
function M.open_item()
  local headline = require("orgmode").instance().agenda:_get_headline()
  if not headline then
    return
  end
  vim.api.nvim_win_close(0, true)
  require("orgmode.utils").goto_headline(headline)
end

return M
