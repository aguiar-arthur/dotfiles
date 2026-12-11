local M = {}

---The lines a visual selection covers, or the cursor's; leaves visual mode.
---@return integer first
---@return integer last
function M.lines()
  local first, last = vim.fn.line("."), vim.fn.line(".")
  if vim.fn.mode():find("^[vV\22]") then
    first, last = math.min(vim.fn.line("v"), last), math.max(vim.fn.line("v"), last)
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false)
  end
  return first, last
end

return M
