local category = require("dotfiles.org.category")
local events = require("dotfiles.org.events")
local folder = require("dotfiles.org.folder")
local window = require("dotfiles.org.window")

local M = {}

local MONTH_WIDTH, GAP = 20, 3
local ns = vim.api.nvim_create_namespace("dotfiles_org_year")

local function time(year, month, day)
  return os.time({ year = year, month = month, day = day, hour = 12 })
end

local function keyword(todo)
  if todo == "TODO" then
    return "@org.keyword.todo"
  end
  return todo == "DONE" and "@org.keyword.done" or "@org.keyword.face." .. todo
end

local function put(view, parts)
  local text = ""
  for _, part in ipairs(parts) do
    local chunk, group = unpack(part)
    if group then
      view.marks[#view.marks + 1] = { #view.lines, #text, #text + #chunk, group }
    end
    text = text .. chunk
  end
  view.lines[#view.lines + 1] = text
end

local function day_group(found, is_today, weekend)
  if is_today then
    return "OrgYearToday"
  end
  if not found then
    return weekend and "OrgYearWeek" or nil
  end
  for _, item in ipairs(found) do
    if item.deadline then
      return "OrgYearDeadline"
    end
  end
  return category.group(found[1].category, "OrgCategoryDay")
end

local function month_block(year, month, by_day, today)
  local name = os.date("%B", time(year, month, 1))
  local left = math.floor((MONTH_WIDTH - vim.api.nvim_strwidth(name)) / 2)
  local right = MONTH_WIDTH - vim.api.nvim_strwidth(name) - left
  local block = {
    rows = { (" "):rep(left) .. name .. (" "):rep(right), "Mo Tu We Th Fr Sa Su" },
    marks = {},
    days = {},
  }
  block.marks[1] = { row = 1, col = left, width = #name, group = "OrgYearMonth" }
  block.marks[2] = { row = 2, col = 0, width = MONTH_WIDTH, group = "OrgYearWeek" }
  local offset = (os.date("*t", time(year, month, 1)).wday + 5) % 7
  local length = os.date("*t", time(year, month + 1, 0)).day
  for week = 0, 5 do
    local cells = {}
    for weekday = 0, 6 do
      local day = week * 7 + weekday - offset + 1
      if day < 1 or day > length then
        cells[#cells + 1] = "  "
      else
        cells[#cells + 1] = ("%2d"):format(day)
        local key = events.key(year, month, day)
        local row, col = week + 3, weekday * 3
        local group = day_group(by_day[key], key == today, weekday >= 5)
        if group then
          block.marks[#block.marks + 1] = { row = row, col = col, width = 2, group = group }
        end
        block.days[#block.days + 1] =
          { row = row, col = col, month = month, day = day, events = by_day[key], key = key }
      end
    end
    block.rows[week + 3] = table.concat(cells, " ")
  end
  return block
end

local function put_months(view, blocks, today)
  for row = 1, #blocks[1].rows do
    local text = " "
    for _, block in ipairs(blocks) do
      for _, mark in ipairs(block.marks) do
        if mark.row == row then
          local col = #text + mark.col
          view.marks[#view.marks + 1] = { #view.lines, col, col + mark.width, mark.group }
        end
      end
      for _, day in ipairs(block.days) do
        if day.row == row then
          local at = vim.tbl_extend("force", day, { line = #view.lines + 1, col = #text + day.col })
          view.days[#view.days + 1] = at
          if day.key == today then
            view.today = at
          end
        end
      end
      text = text .. block.rows[row] .. (" "):rep(GAP)
    end
    text = text:gsub("%s+$", "")
    if text ~= "" then
      view.lines[#view.lines + 1] = text
    end
  end
end

local function put_event(view, year, event)
  local weekday = os.date("%a", time(year, event.month, event.day))
  local parts = {
    { "   " },
    { ("%2d %s"):format(event.day, weekday), event.deadline and "@org.agenda.deadline" or nil },
    { "  " },
    { event.category, category.group(event.category) },
    { ": " },
  }
  if event.todo then
    vim.list_extend(parts, { { event.todo, keyword(event.todo) }, { " " } })
  end
  parts[#parts + 1] = { event.title }
  if #event.tags > 0 then
    local tags = ":" .. table.concat(event.tags, ":") .. ":"
    vim.list_extend(parts, { { "  " }, { tags, "@org.tag" } })
  end
  put(view, parts)
  view.items[#view.lines] = event
end

function M.layout(year, dated, width, today)
  local view = { year = year, lines = {}, marks = {}, days = {}, items = {} }
  local by_day = {}
  for _, event in ipairs(dated) do
    by_day[event.key] = by_day[event.key] or {}
    table.insert(by_day[event.key], event)
  end
  put(view, { { " " .. year, "OrgYearTitle" } })
  put(view, {
    {
      " f next · b previous · . now · Enter opens or adds · weekly routines left out",
      "OrgYearWeek",
    },
  })

  local columns = math.max(1, math.min(4, math.floor((width + GAP) / (MONTH_WIDTH + GAP))))
  for first = 1, 12, columns do
    local blocks = {}
    for month = first, math.min(first + columns - 1, 12) do
      blocks[#blocks + 1] = month_block(year, month, by_day, today)
    end
    put(view, {})
    put_months(view, blocks, today)
  end

  local month
  for _, event in ipairs(dated) do
    if event.month ~= month then
      month = event.month
      put(view, {})
      put(view, { { " " .. os.date("%B", time(year, month, 1)), "OrgYearMonth" } })
    end
    put_event(view, year, event)
  end
  if #dated == 0 then
    put(view, {})
    put(view, { { "   Nothing dated this year", "OrgYearWeek" } })
  end
  return view
end

local state

local function at_cursor()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local item = state.items[row]
  if item then
    return { month = item.month, day = item.day, events = { item } }
  end
  for _, day in ipairs(state.days) do
    if day.line == row and col >= day.col and col < day.col + 2 then
      return day
    end
  end
end

local function footer()
  if vim.api.nvim_win_get_config(0).relative == "" then
    return
  end
  local at = at_cursor()
  local text = ""
  if at then
    local names = vim.tbl_map(function(event)
      return event.category .. ": " .. event.title
    end, at.events or {})
    local what = at.events and table.concat(names, ", ") or "Enter adds an event"
    local month = os.date("%b", time(state.year, at.month, 1))
    text = (" %d %s · %s "):format(at.day, month, what)
  end
  vim.api.nvim_win_set_config(0, { footer = text, footer_pos = "center" })
end

local function draw(year)
  local files = require("orgmode").instance().files
  files:load():wait(5000)
  local width = vim.api.nvim_win_get_width(0) - 2
  state = M.layout(year, events.of(year, files:all()), width, os.date("%Y-%m-%d"))
  vim.bo.modifiable = true
  vim.api.nvim_buf_set_lines(0, 0, -1, false, state.lines)
  vim.bo.modifiable = false
  vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
  for _, mark in ipairs(state.marks) do
    local line, from, to, group = unpack(mark)
    to = math.min(to, #state.lines[line + 1])
    if from < to then
      vim.api.nvim_buf_set_extmark(0, ns, line, from, { end_col = to, hl_group = group })
    end
  end
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  if state.today then
    vim.api.nvim_win_set_cursor(0, { state.today.line, state.today.col })
  end
  footer()
end

local function open_window()
  return vim.iter(vim.api.nvim_list_wins()):find(function(win)
    return vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "orgyear"
  end)
end

function M.open(year)
  -- why: the drawing on screen is the only one the keys know about
  local open = open_window()
  if open then
    vim.api.nvim_set_current_win(open)
    return
  end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  window.float(buf, " Calendar ", 92, vim.o.lines - 6)
  vim.bo[buf].filetype = "orgyear"
  vim.api.nvim_create_autocmd("CursorMoved", { buffer = buf, callback = footer })
  draw(year or tonumber(os.date("%Y")))
end

function M.shift(by)
  draw(by == 0 and tonumber(os.date("%Y")) or state.year + by)
end

local function add_event(when)
  local template = require("orgmode.capture.template"):new({
    description = "Event",
    template = "* %?\n  " .. os.date("<%Y-%m-%d %a>", when),
    target = folder.calendar(),
  })
  require("orgmode").instance().capture:open_template(template)
end

function M.open_item()
  local at = at_cursor()
  if not at then
    return
  end
  if at.events then
    window.goto_headline(at.events[1].headline)
    return
  end
  vim.api.nvim_win_close(0, true)
  add_event(time(state.year, at.month, at.day))
end

return M
