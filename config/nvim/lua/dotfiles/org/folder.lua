local M = {}

function M.in_folder(path, pick)
  if vim.fn.isdirectory(path) == 0 then
    vim.notify("No Org folder yet: " .. path .. " (Space n c creates it)", vim.log.levels.WARN)
    return
  end
  pick(path)
end

return M
