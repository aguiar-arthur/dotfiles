local M = {}

local labeler
local PILL = require("dotfiles.icons").PILL

function M.set_labeler(fn)
  labeler = fn
end

local function tiled(win)
  return not require("dotfiles.windows").floating(win)
end

local function file(tab)
  local focused = vim.api.nvim_tabpage_get_win(tab)
  local win = tiled(focused) and focused
    or vim.iter(vim.api.nvim_tabpage_list_wins(tab)):find(tiled)
    or focused
  return vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win))
end

local function name(tab)
  local label = labeler and labeler(tab)
  if label then
    return label, "󰊢"
  end
  local path = file(tab)
  if path == "" then
    return "[No Name]", "󰈔"
  end
  local tail = vim.fn.fnamemodify(path, ":t")
  local ok, icons = pcall(require, "mini.icons")
  return tail, ok and icons.get("file", tail) or "󰈔"
end

function M.render()
  local current = vim.api.nvim_get_current_tabpage()
  local parts = {}
  for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
    local label, icon = name(tab)
    label = label:gsub("%%", "%%%%")
    local kind = require("dotfiles.tabs").review(tab) and "UserTabReview" or "UserTab"
    local hl = tab == current and kind .. "Sel" or kind
    local cap = tab == current and ("%%#%sCap#"):format(hl) or ("%%#%s#"):format(hl)
    parts[#parts + 1] = ("%%%dT%s%s%%#%s# %s %s %s%s%%T"):format(
      vim.api.nvim_tabpage_get_number(tab),
      cap,
      tab == current and PILL.left or " ",
      hl,
      icon,
      label,
      cap,
      tab == current and PILL.right or " "
    )
  end
  return table.concat(parts) .. "%#TabLineFill#%T"
end

return M
