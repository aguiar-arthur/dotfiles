local M = {}

function M.wanted(argv)
  return not vim.tbl_contains(argv, "-d") and not vim.tbl_contains(argv, "--headless")
end

return M
