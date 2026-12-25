local M = {}

local function output(message, indent)
  if message == "" then
    return {}
  end
  local ret = { "", indent .. "#+RESULTS:" }
  for _, line in ipairs(vim.split(message, "\n", { plain = true })) do
    ret[#ret + 1] = indent .. (line == "" and ":" or ": " .. line)
  end
  return ret
end

local function written(lines, last)
  local row = last + 1
  while lines[row] and lines[row]:match("^%s*$") do
    row = row + 1
  end
  if not (lines[row] or ""):lower():match("^%s*#%+results[^:]*:%s*$") then
    return last
  end
  while (lines[row + 1] or ""):match("^%s*:%s") or (lines[row + 1] or ""):match("^%s*:$") do
    row = row + 1
  end
  return row
end

function M.write(buf, last, message)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local indent = lines[last]:match("^%s*")
  vim.api.nvim_buf_set_lines(buf, last, written(lines, last), false, output(message, indent))
end

return M
