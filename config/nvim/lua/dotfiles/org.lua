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

function M.in_folder(path, pick)
  if vim.fn.isdirectory(path) == 0 then
    vim.notify("No Org folder yet: " .. path .. " (Space n c creates it)", vim.log.levels.WARN)
    return
  end
  pick(path)
end

local smeared

-- why: smear-cursor draws a cursor of its own, over slides that hide the real one
function M.hold_smear(presenting)
  local smear = package.loaded.smear_cursor
  if not smear then
    return
  end
  if presenting then
    smeared = smear.enabled
    smear.enabled = false
  elseif smeared then
    smear.enabled = true
  end
end

function M.run_block()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local first, last = M.block(0, row)
  if not first or last - first < 2 then
    vim.notify("No code block under the cursor", vim.log.levels.WARN)
    return
  end
  -- why: sniprun drops the body's first line when the cursor is on #+begin but the range is not
  require("sniprun.api").run_range(row == first and first or first + 1, last - 1)
end

return M
