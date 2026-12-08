local M = {}

local function src(line, edge)
  return line:lower():match("^%s*#%+" .. edge .. "_src") ~= nil
end

function M.block(buf, row)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local first
  for i = row, 1, -1 do
    if src(lines[i], "end") and i ~= row then
      return nil
    end
    if src(lines[i], "begin") then
      first = i
      break
    end
  end
  if not first then
    return nil
  end
  for i = math.max(row, first + 1), #lines do
    if src(lines[i], "begin") then
      return nil
    end
    if src(lines[i], "end") then
      return first, i
    end
  end
end

function M.jump_block(forward, count)
  for _ = 1, count or vim.v.count1 do
    if vim.fn.search([[\c^\s*#+begin_]], forward and "W" or "bW") == 0 then
      return
    end
  end
end

function M.run_block()
  local first, last = M.block(0, vim.api.nvim_win_get_cursor(0)[1])
  if not first or last - first < 2 then
    vim.notify("No code block under the cursor", vim.log.levels.WARN)
    return
  end
  vim.cmd(("%d,%dSnipRun"):format(first + 1, last - 1))
end

return M
