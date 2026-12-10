local session = require("dotfiles.git.session")

local M = {}

local function command(revisions)
  local diff = { "git", "-C", revisions.root, "diff", "--no-color", "--no-ext-diff" }
  local base, target = revisions.base, revisions.target
  if not base then
    return vim.list_extend(diff, { "HEAD" })
  end
  if target == ":0" then
    return vim.list_extend(diff, { "--cached", base })
  end
  if target == "WORKING" or not target then
    return vim.list_extend(diff, { base })
  end
  return vim.list_extend(diff, { base, target })
end

local CONTEXT = 3

local function changed(line)
  return line ~= nil and line.sign ~= " "
end

local function context(body, from, step)
  local found = {}
  for i = from, from + step * (CONTEXT - 1), step do
    if not body[i] or changed(body[i]) then
      break
    end
    found[#found + 1] = i
  end
  return found
end

local function change(path, scope, body, first, last)
  local before, after = context(body, first - 1, -1), context(body, last + 1, 1)
  local from, to = before[#before] or first, after[#after] or last
  local old, new, lines = 0, 0, {}
  for i = from, to do
    old = old + (body[i].sign ~= "+" and 1 or 0)
    new = new + (body[i].sign ~= "-" and 1 or 0)
    lines[#lines + 1] = body[i].text
  end
  -- why: git names the last unindented line above its own hunk, not above each change inside it
  local joined, unindented = false, nil
  for i = 1, first - 1 do
    joined = joined or changed(body[i])
    local above = body[i].sign ~= "+" and body[i].text:sub(2) or ""
    unindented = above:match("^[%a_$]") and above or unindented
  end
  scope = joined and unindented or scope
  local header = ("@@ -%d,%d +%d,%d @@ %s"):format(body[from].old, old, body[from].new, new, scope)
  table.insert(lines, 1, header)
  local start = body[first]
  local side = start.sign == "+" and "modified" or "original"
  return {
    path = path,
    scope = scope,
    side = side,
    line = side == "modified" and start.new or start.old,
    first = vim.trim(start.text:sub(2)),
    lines = lines,
  }
end

function M.parse(text)
  local blocks, path, block, old, new = {}, nil, nil, 0, 0
  for line in (text .. "\n"):gmatch("(.-)\n") do
    local sign = line:sub(1, 1)
    if line:match("^diff %-%-git ") then
      path, block = line:match(" b/(.+)$"), nil
    elseif line:match("^%+%+%+ b/") then
      path = line:sub(7)
    elseif line:match("^@@") then
      local a, c, scope = line:match("^@@ %-(%d+)[,%d]* %+(%d+)[,%d]* @@ ?(.*)$")
      old, new = tonumber(a), tonumber(c)
      block = { path = path, scope = scope or "", body = {} }
      blocks[#blocks + 1] = block
    elseif block and (sign == " " or sign == "+" or sign == "-") then
      table.insert(block.body, { sign = sign, text = line, old = old, new = new })
      old = old + (sign ~= "+" and 1 or 0)
      new = new + (sign ~= "-" and 1 or 0)
    end
  end
  local hunks = {}
  for _, found in ipairs(blocks) do
    local body, first = found.body, nil
    for i = 1, #body do
      if changed(body[i]) then
        first = first or i
        if not changed(body[i + 1]) then
          hunks[#hunks + 1] = change(found.path, found.scope, body, first, i)
          first = nil
        end
      end
    end
  end
  return hunks
end

local PREVIEW = 200

local function untracked(root, path)
  local name = root .. "/" .. path
  if vim.fn.filereadable(name) ~= 1 then
    return nil
  end
  local text = vim.fn.readfile(name, "", PREVIEW)
  local binary = vim.iter(text):any(function(line)
    return line:find("\n", 1, true) ~= nil
  end)
  if #text == 0 or binary then
    return nil
  end
  local first = vim.iter(text):find(function(line)
    return line:find("%S") ~= nil
  end)
  local lines = vim.tbl_map(function(line)
    return "+" .. line
  end, text)
  table.insert(lines, 1, ("@@ -0,0 +1,%d @@ new file"):format(#text))
  return {
    path = path,
    scope = "",
    side = "modified",
    line = 1,
    first = vim.trim(first or ""),
    lines = lines,
  }
end

local function entry(tab, path)
  return vim.iter(session.files(tab)):find(function(file)
    return file.path == path
  end)
end

function M.jump(tab, hunk)
  local file = entry(tab, hunk.path)
  if not file then
    return
  end
  local function land(ev)
    if not ev or (ev.data.tabpage == tab and ev.data.path == hunk.path) then
      vim.cmd("normal! zvzz")
      return true
    end
  end
  local current = session.current(tab)
  local here = current and current.path == hunk.path
  local target = { tabpage = tab, side = hunk.side, line = hunk.line }
  if here then
    if require("codediff").jump_to(target) then
      land()
    end
    return
  end
  local elsewhere = vim.tbl_extend("force", target, { path = hunk.path, group = file.group })
  if require("codediff").jump_to(elsewhere) then
    -- why: codediff jumps on the new file's CodeDiffRender; made after its own, this runs next
    vim.api.nvim_create_autocmd("User", { pattern = "CodeDiffRender", callback = land })
  end
end

function M.list(tab, callback)
  local revisions = session.revisions(tab)
  if not revisions then
    return callback(nil)
  end
  vim.system(
    command(revisions),
    { text = true },
    vim.schedule_wrap(function(result)
      local listed, new = {}, {}
      for _, file in ipairs(session.files(tab)) do
        listed[file.path] = true
        if file.status == "??" then
          new[#new + 1] = untracked(revisions.root, file.path)
        end
      end
      local found = vim.tbl_filter(function(hunk)
        return listed[hunk.path]
      end, result.code == 0 and M.parse(result.stdout) or {})
      vim.list_extend(found, new)
      table.sort(found, function(a, b)
        if a.path ~= b.path then
          return a.path < b.path
        end
        return a.line < b.line
      end)
      callback(found)
    end)
  )
end

function M.pick()
  local tab = vim.api.nvim_get_current_tabpage()
  M.list(tab, function(hunks)
    if not hunks then
      vim.notify("Not in a review with a file list", vim.log.levels.WARN)
      return
    end
    if #hunks == 0 then
      vim.notify("No hunks in the files listed")
      return
    end
    Snacks.picker.pick({
      title = "Hunks of this review",
      items = vim.tbl_map(function(hunk)
        return vim.tbl_extend("force", hunk, {
          text = table.concat({ hunk.path, hunk.scope, hunk.first }, " "),
          preview = { text = table.concat(hunk.lines, "\n"), ft = "diff" },
        })
      end, hunks),
      format = function(item)
        return {
          { item.path, "SnacksPickerFile" },
          { ":" .. item.line, "SnacksPickerRow" },
          { "  " .. item.scope, "Function" },
          { "  " .. item.first, "Comment" },
        }
      end,
      preview = "preview",
      confirm = function(picker, item)
        picker:close()
        if item then
          M.jump(tab, item)
        end
      end,
    })
  end)
end

local QUESTION = "Explain this change and point out anything wrong with it."

local SENT = 400

local function shown(tab)
  local original, modified = session.windows(tab)
  local found = {}
  for name, win in pairs({ original = original, modified = modified }) do
    if vim.api.nvim_win_is_valid(win) then
      found[name] = win
    end
  end
  return found
end

local function change_at(tab, win, which)
  if session.single(tab) then
    local count = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(win))
    return { [which] = { start_line = 1, end_line = count + 1 } }
  end
  local line = vim.api.nvim_win_get_cursor(win)[1]
  return vim.iter(session.hunks(tab)):find(function(found)
    local range = found[which]
    return range.start_line <= line and line < math.max(range.end_line, range.start_line + 1)
  end)
end

function M.prompt(tab, win, question)
  local sides = shown(tab)
  local which = win == sides.original and "original" or win == sides.modified and "modified" or nil
  local change = which and change_at(tab, win, which)
  if not change then
    return nil
  end
  local diff = {}
  for _, side in ipairs({ { "original", "-" }, { "modified", "+" } }) do
    local side_win, range = sides[side[1]], change[side[1]]
    if side_win and range then
      local buf = vim.api.nvim_win_get_buf(side_win)
      for _, text in
        ipairs(vim.api.nvim_buf_get_lines(buf, range.start_line - 1, range.end_line - 1, false))
      do
        diff[#diff + 1] = side[2] .. text
      end
    end
  end
  if #diff > SENT then
    local rest = #diff - SENT
    diff = vim.list_slice(diff, 1, SENT)
    diff[#diff + 1] = ("... %d more lines"):format(rest)
  end
  local side = session.side(vim.api.nvim_win_get_buf(sides.modified or sides.original), tab) or {}
  local scope = require("dotfiles.git.bars").scope(win)
  return table.concat({
    ("About this change in %s%s, from the review %s:"):format(
      side.path or "?",
      scope and " (" .. scope .. ")" or "",
      require("dotfiles.git.review").label(tab)
    ),
    "```diff",
    table.concat(diff, "\n"),
    "```",
    question and vim.trim(question) ~= "" and question or QUESTION,
  }, "\n")
end

function M.ask()
  local tab, win = vim.api.nvim_get_current_tabpage(), vim.api.nvim_get_current_win()
  if not M.prompt(tab, win) then
    vim.notify("The cursor is on no hunk of a review", vim.log.levels.WARN)
    return
  end
  for _, side_win in pairs(shown(tab)) do
    local side = session.side(vim.api.nvim_win_get_buf(side_win), tab)
    if side and side.path and require("dotfiles.claude").refuse(side.path) then
      return
    end
  end
  vim.ui.input({ prompt = "Ask Claude about this hunk: ", default = "" }, function(question)
    if question then
      require("dotfiles.claude").send(M.prompt(tab, win, question))
    end
  end)
end

return M
