local M = {}

local FRAMES = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }

local pending

local function namespace()
  return vim.api.nvim_create_namespace("dotfiles_snip")
end

local function paint(run, virt_lines)
  if not vim.api.nvim_buf_is_valid(run.buf) then
    return
  end
  local row = vim.api.nvim_buf_get_extmark_by_id(run.buf, namespace(), run.id, {})[1]
  if row then
    vim.api.nvim_buf_set_extmark(run.buf, namespace(), row, 0, {
      id = run.id,
      virt_lines = virt_lines,
    })
  end
end

local function finish()
  local run = pending
  pending = nil
  if run then
    run.timer:stop()
    run.timer:close()
  end
  return run
end

local function write(run, message)
  if not vim.api.nvim_buf_is_valid(run.buf) then
    return true
  end
  local row = vim.api.nvim_buf_get_extmark_by_id(run.buf, namespace(), run.id, {})[1]
  local _, last = require("dotfiles.org.blocks").block(run.buf, row + 1)
  if not last then
    return false
  end
  vim.api.nvim_buf_del_extmark(run.buf, namespace(), run.id)
  require("dotfiles.org.results").write(run.buf, last, message)
  return true
end

local function config(buf)
  local values = require("sniprun").config_values
  local file = vim.api.nvim_buf_get_name(buf)
  local python = require("dotfiles.python")
  local venv = python.venv(vim.fs.dirname(file)) or python.venv(vim.fn.getcwd())
  -- why: sniprun splits the interpreter at spaces, and a missing one never answers
  if not venv or venv:find("%s") then
    return values
  end
  return vim.tbl_deep_extend("force", values, {
    interpreter_options = { Python3_original = { interpreter = venv } },
  })
end

local function answer(result)
  local run = finish()
  local message = result.message:gsub("\n+$", "")
  local ok = result.status == "ok"
  if not run then
    if message ~= "" then
      vim.notify(message, ok and vim.log.levels.INFO or vim.log.levels.ERROR)
    end
    return
  end
  if run.write and ok and write(run, message) then
    return
  end
  local lines = {}
  if message ~= "" then
    local highlight = ok and "SniprunVirtualTextOk" or "SniprunVirtualTextErr"
    lines[1] = { { "" } }
    for _, line in ipairs(vim.split(message, "\n", { plain = true })) do
      lines[#lines + 1] = { { line, highlight } }
    end
    lines[#lines + 1] = { { "" } }
  end
  paint(run, lines)
end

local function close()
  local run = finish()
  vim.api.nvim_buf_clear_namespace(0, namespace(), 0, -1)
  if run then
    if vim.api.nvim_buf_is_valid(run.buf) then
      vim.api.nvim_buf_clear_namespace(run.buf, namespace(), 0, -1)
    end
    -- why: an answer on its way would be taken for the next run's
    require("sniprun").reset()
  end
end

function M.run(first, last, opts)
  -- why: sniprun's answers do not say which run they are for, so only one runs at a time
  if pending then
    vim.notify("A block is already running (,bc stops it)", vim.log.levels.WARN)
    return
  end
  local api = require("sniprun.api")
  local buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_clear_namespace(buf, namespace(), last - 1, last)
  local run = {
    buf = buf,
    write = opts and opts.write,
    id = vim.api.nvim_buf_set_extmark(buf, namespace(), last - 1, 0, {}),
    timer = assert(vim.uv.new_timer()),
  }
  pending = run
  local started, tick = vim.uv.hrtime(), 0
  local function turn()
    if pending ~= run then
      return
    end
    tick = tick + 1
    local seconds = math.floor((vim.uv.hrtime() - started) / 1e9)
    local text = FRAMES[tick % #FRAMES + 1] .. " running"
    if seconds > 0 then
      text = ("%s %ds"):format(text, seconds)
    end
    paint(run, { { { "" } }, { { text, "Comment" } } })
  end
  turn()
  run.timer:start(100, 100, vim.schedule_wrap(turn))
  api.run_range(first, last, nil, config(buf))
end

function M.run_selection()
  M.run(require("dotfiles.selection").lines())
end

function M.run_block(opts)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local first, last = require("dotfiles.org.blocks").block(0, row)
  if not first or last - first < 2 then
    vim.notify("No code block under the cursor", vim.log.levels.WARN)
    return
  end
  -- why: sniprun drops the body's first line when the cursor is on #+begin but the range is not
  M.run(row == first and first or first + 1, last - 1, opts)
end

function M.write_block()
  M.run_block({ write = true })
end

function M.setup()
  local api = require("sniprun.api")
  api.register_listener(answer)
  api.register_closer(close)
end

return M
