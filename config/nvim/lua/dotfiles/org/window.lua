local M = {}

local function fit(win)
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  local lines = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(win))
  local height = math.min(math.max(lines + 1, 20), vim.o.lines - 6)
  local config = vim.api.nvim_win_get_config(win)
  config.height = height
  config.row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1)
  vim.api.nvim_win_set_config(win, config)
end

function M.float(buf, title, width, height)
  width = math.min(width, vim.o.columns - 6)
  height = math.min(height, vim.o.lines - 6)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    title = title,
    title_pos = "center",
  })
  vim.wo[0][0].foldcolumn = "1"
  return win
end

function M.open(name)
  local agenda = name == "orgagenda"
  local title = agenda and " Agenda " or " Capture "
  local win = M.float(vim.fn.bufadd(name), title, 92, agenda and 32 or 16)
  vim.wo[0][0].cursorline = agenda
  if agenda then
    -- why: orgmode draws the blocks after this returns, and again on every redraw
    vim.api.nvim_buf_attach(vim.api.nvim_win_get_buf(win), false, {
      on_lines = function()
        if not vim.api.nvim_win_is_valid(win) then
          return true
        end
        vim.schedule(function()
          fit(win)
        end)
      end,
    })
  end
end

function M.goto_headline(headline)
  vim.api.nvim_win_close(0, true)
  require("orgmode.utils").goto_headline(headline)
end

-- why: orgmode opens an item in the agenda's own window, or splits it, which a float cannot
function M.open_item()
  local headline = require("orgmode").instance().agenda:get_headline_at_cursor()
  if headline then
    M.goto_headline(headline)
  end
end

return M
