local M = {}

function M.key(year, month, day)
  return ("%04d-%02d-%02d"):format(year, month, day)
end

local function occurrences(date, year, add)
  if date:has_date_range_end() then
    local at = date
    while at.timestamp <= date.related_date.timestamp and at.year <= year do
      add(at)
      at = at:add({ day = 1 })
    end
    return
  end
  local repeater = date:get_repeater()
  -- why: weekly and daily routines would mark most of the year
  if repeater and repeater:match("%d[hdw]") then
    return
  end
  local step = repeater and (repeater:gsub("^%.", ""):gsub("^%+%+", "+"))
  local at = date
  while at.year <= year do
    add(at)
    local after = step and at:adjust(step)
    -- why: a repeat of zero never moves and would hang the editor
    if not after or after.timestamp <= at.timestamp then
      return
    end
    at = after
  end
end

local function shown(headline, date)
  if not date.active or date:is_closed() or date.is_date_range_end then
    return false
  end
  return not (headline:is_done() and (date:is_deadline() or date:is_scheduled()))
end

local function event(headline, date, at)
  return {
    key = M.key(at.year, at.month, at.day),
    month = at.month,
    day = at.day,
    deadline = date:is_deadline(),
    category = headline:get_category(),
    todo = headline:get_todo(),
    tags = headline:get_tags(),
    title = vim.trim((headline:get_title():gsub("%s*<[^>]*>%-?%-?", ""))),
    headline = headline,
  }
end

function M.of(year, files)
  local found = {}
  for _, file in ipairs(files) do
    for _, headline in ipairs(file:is_archive_file() and {} or file:get_headlines()) do
      for _, date in ipairs(headline:is_archived() and {} or headline:get_all_dates()) do
        if shown(headline, date) then
          occurrences(date, year, function(at)
            if at.year == year then
              found[#found + 1] = event(headline, date, at)
            end
          end)
        end
      end
    end
  end
  table.sort(found, function(a, b)
    if a.key ~= b.key then
      return a.key < b.key
    end
    return a.title < b.title
  end)
  return found
end

return M
