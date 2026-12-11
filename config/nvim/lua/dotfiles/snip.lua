local M = {}

local FRAMES = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }

local function waiting(buf, row)
  local ns = vim.api.nvim_create_namespace("sniprun")
  vim.api.nvim_buf_clear_namespace(buf, ns, row, row + 1)
  local started, tick, id = vim.uv.hrtime(), 0, nil
  local timer = assert(vim.uv.new_timer())
  local function draw()
    if timer:is_closing() then
      return
    end
    local valid = vim.api.nvim_buf_is_valid(buf)
    if valid and id then
      row = vim.api.nvim_buf_get_extmark_by_id(buf, ns, id, {})[1]
    end
    if not valid or not row then
      timer:stop()
      timer:close()
      return
    end
    tick = tick + 1
    local seconds = math.floor((vim.uv.hrtime() - started) / 1e9)
    local text = FRAMES[tick % #FRAMES + 1] .. " running"
    if seconds > 0 then
      text = ("%s %ds"):format(text, seconds)
    end
    id = vim.api.nvim_buf_set_extmark(buf, ns, row, 0, {
      id = id,
      virt_lines = { { { "" } }, { { text, "Comment" } } },
    })
  end
  draw()
  timer:start(100, 100, vim.schedule_wrap(draw))
  return function(line)
    if not timer:is_closing() and row == line and vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_del_extmark(buf, ns, id)
    end
  end
end

-- why: sniprun has no setting for either, so its two Lua doors are wrapped
function M.setup()
  local sniprun, display = require("sniprun"), require("sniprun.display")
  local running = {}
  local notify = sniprun.notify
  sniprun.notify = function(method, ...)
    if method == "run" then
      local _, last = ...
      running[#running + 1] = waiting(vim.api.nvim_get_current_buf(), last - 1)
    end
    return notify(method, ...)
  end
  local draw = display.display_virt_line
  display.display_virt_line = function(namespace, line, message, highlight)
    -- why: the result lands in the buffer then current, which may not be the one that asked
    for _, done in ipairs(running) do
      done(line)
    end
    running = {}
    return draw(namespace, line, "\n" .. message:gsub("\n+$", ""), highlight)
  end
end

return M
