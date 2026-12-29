local T = dofile(vim.env.DOT .. "/tests/lib.lua")

T.case("code blocks", function()
  local org = require("dotfiles.org.blocks")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    "* Heading",
    "#+begin_src bash",
    "echo a",
    "#+END_SRC",
    "text",
    "#+BEGIN_SRC python",
    "print(1)",
  })
  T.eq("org: inside a block, its delimiters", { org.block(buf, 3) }, { 2, 4 })
  T.eq("org: on the begin line", { org.block(buf, 2) }, { 2, 4 })
  T.eq("org: on the end line", { org.block(buf, 4) }, { 2, 4 })
  T.eq("org: outside any block, none", { org.block(buf, 5) }, {})
  T.eq("org: above every block, none", { org.block(buf, 1) }, {})
  T.eq("org: a block never closed, none", { org.block(buf, 7) }, {})
end)

T.case("running a block", function()
  local sent
  local org = require("dotfiles.org.run")
  T.stub(org, "run", function(from, to)
    sent = { from, to }
  end)
  vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(false, true))
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "#+begin_src bash", "a=1", "echo $a", "#+end_src" })
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  org.run_block()
  T.eq("org: ,be sends every line of the body to sniprun", sent, { 2, 3 })
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  org.run_block()
  T.eq("org: on the begin line the range starts there", sent, { 1, 3 })
end)

T.case("a block running with sniprun", function()
  local sent, answer, close, warned, resets, python = {}, nil, nil, nil, 0, nil
  T.stub(package.loaded, "sniprun", {
    config_values = {},
    reset = function()
      resets = resets + 1
    end,
  })
  T.stub(package.loaded, "sniprun.api", {
    run_range = function(from, to, _, config)
      sent[#sent + 1] = { from, to }
      python = vim.tbl_get(config, "interpreter_options", "Python3_original", "interpreter")
    end,
    register_listener = function(f)
      answer = f
    end,
    register_closer = function(f)
      close = f
    end,
  })
  T.stub(vim, "notify", function(message)
    warned = message
  end)
  local snip = require("dotfiles.org.run")
  snip.setup()
  vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(false, true))
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "#+begin_src bash", "sleep 9", "#+end_src" })
  local ns = vim.api.nvim_create_namespace("dotfiles_snip")
  local function shown()
    local rows = {}
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })) do
      for _, line in ipairs(mark[4].virt_lines or {}) do
        rows[#rows + 1] = line[1][1]
      end
    end
    return rows
  end
  snip.run(2, 2)
  local first = shown()
  T.eq("org: under the block, a row of air and a mark that it is running", {
    first[1],
    first[2] and first[2]:find("running", 1, true) ~= nil,
  }, { "", true })
  vim.wait(250)
  T.eq("org: and the mark turns", shown()[2] ~= first[2], true)
  snip.run(2, 2)
  T.eq("org: a second block waits its turn, and is told so", {
    #sent,
    warned and warned:find("already running", 1, true) ~= nil,
  }, { 1, true })
  answer({ status = "ok", message = "out\nput\n\n" })
  T.eq("org: the answer takes the mark's place, air around it", shown(), { "", "out", "put", "" })
  vim.wait(250)
  T.eq("org: and stays", shown(), { "", "out", "put", "" })
  snip.run(2, 2)
  answer({ status = "ok", message = "" })
  T.eq("org: nothing printed, nothing left", shown(), {})
  close()
  T.eq("org: clearing with nothing running leaves sniprun alone", resets, 0)
  snip.run(2, 2)
  close()
  T.eq("org: clearing a running block stops sniprun", { shown(), resets }, { {}, 1 })
  warned = nil
  answer({ status = "error", message = "late" })
  T.eq("org: an answer with no block waiting is only shown", { shown(), warned }, { {}, "late" })

  local function text()
    return vim.api.nvim_buf_get_lines(0, 0, -1, false)
  end
  local block = { "#+begin_src bash", "sleep 9", "#+end_src" }
  vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.list_extend(vim.deepcopy(block), { "", "after" }))
  vim.api.nvim_win_set_cursor(0, { 2, 0 })
  snip.write_block()
  vim.api.nvim_buf_set_lines(0, 0, 0, false, { "typed meanwhile" })
  answer({ status = "ok", message = "a\n\nb\n" })
  local results = { "", "#+RESULTS:", ": a", ":", ": b", "", "after" }
  local before = vim.list_extend({ "typed meanwhile" }, block)
  T.eq("org: ,bw writes the results under its block", {
    text(),
    shown(),
  }, { vim.list_extend(vim.deepcopy(before), results), {} })
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  snip.write_block()
  answer({ status = "error", message = "broke" })
  T.eq("org: an error is shown and leaves the written results", {
    #text(),
    shown(),
  }, { 11, { "", "broke", "" } })
  snip.write_block()
  answer({ status = "ok", message = "new" })
  T.eq(
    "org: a new run replaces them and nothing after",
    text(),
    vim.list_extend(vim.deepcopy(before), { "", "#+RESULTS:", ": new", "", "after" })
  )
  snip.write_block()
  answer({ status = "ok", message = "" })
  T.eq(
    "org: nothing printed removes them",
    text(),
    vim.list_extend(vim.deepcopy(before), { "", "after" })
  )

  T.stub(vim.env, "VIRTUAL_ENV", nil)
  local root = T.dir({ [".venv/bin/python"] = { "#!/bin/sh" }, ["notes/a.org"] = block })
  vim.fn.setfperm(root .. "/.venv/bin/python", "rwxr-xr-x")
  vim.cmd.edit(root .. "/notes/a.org")
  snip.run(2, 2)
  answer({ status = "ok", message = "" })
  T.eq(
    "org: Python is the one of the file's venv",
    vim.uv.fs_realpath(python),
    vim.uv.fs_realpath(root .. "/.venv/bin/python")
  )
end)

T.case("languages of code blocks", function()
  vim.cmd.edit(vim.fn.tempname() .. ".org")
  local wanted = { zsh = "bash", yml = "yaml", rs = "rust", python3 = "python", clj = "clojure" }
  for name, lang in pairs(wanted) do
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "#+begin_src " .. name, "a", "#+end_src" })
    local parser = vim.treesitter.get_parser(0, "org")
    parser:parse(true)
    T.eq("org: a " .. name .. " block is colored as " .. lang, vim.tbl_keys(parser:children()), {
      lang,
    })
  end
end)

T.case("pictures in the text", function()
  local root = T.dir({ ["pic.png"] = { "x" }, ["a.org"] = { "[[file:pic.png]]" } })
  vim.cmd.edit(root .. "/a.org")
  local found = {}
  Snacks.image.doc.find(0, function(matches)
    found = matches
  end)
  vim.wait(2000, function()
    return #found > 0
  end)
  T.eq(
    "org: a link to a picture is an image",
    vim.fs.basename((found[1] or {}).src or ""),
    "pic.png"
  )
end)

T.case("the agenda", function()
  local today = os.date("%Y-%m-%d")
  local soon = os.date("%Y-%m-%d", os.time() + 3 * 24 * 60 * 60)
  local root = T.dir({
    ["tasks.org"] = {
      "* TODO loose",
      "* NEXT chosen",
      "* WAIT blocked",
      "* TODO late",
      "  DEADLINE: <2020-01-01 Wed>",
      "* TODO now",
      "  SCHEDULED: <" .. today .. ">",
      "* DONE finished",
      "  SCHEDULED: <" .. today .. ">",
      "* DONE met",
      "  DEADLINE: <" .. today .. ">",
      "* TODO soon",
      "  SCHEDULED: <" .. soon .. ">",
    },
    ["inbox.org"] = { "* jotted", "** under it", "* TODO caught", "* DONE cleared" },
    ["notes/deep/a.org"] = { "* TODO noted" },
    ["archive/old.org"] = { "* TODO archived" },
    ["slides/deck.org"] = { "* TODO slide" },
  })
  T.stub(require("config.settings").org, "dir", root)
  local orgmode = require("orgmode")
  local agenda = orgmode.instance().agenda
  local files = require("orgmode.files"):new({ paths = require("dotfiles.org.folder").agenda() })
  files:load():wait(5000)
  T.stub(agenda, "files", files)
  T.stub(vim.o, "lines", 60)
  agenda:open_by_key("d"):wait(5000)
  local section, seen = nil, {}
  for _, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
    local titles = { "Today and overdue", "Next 7 days", "Next", "Waiting", "Not planned", "Inbox" }
    for _, title in ipairs(titles) do
      section = vim.endswith(line, "  " .. title) and title or section
    end
    for _, task in ipairs({
      "loose",
      "chosen",
      "blocked",
      "late",
      "now",
      "finished",
      "met",
      "noted",
      "soon",
      "archived",
      "slide",
      "jotted",
      "under it",
      "caught",
      "cleared",
    }) do
      if line:find("%u+ " .. task) or line:find("inbox:%s+" .. task) then
        seen[task] = section
      end
    end
  end
  T.eq("org: the dashboard sorts tasks, without done ones, archive and slides", seen, {
    late = "Today and overdue",
    now = "Today and overdue",
    chosen = "Next",
    blocked = "Waiting",
    loose = "Not planned",
    noted = "Not planned",
    soon = "Next 7 days",
    caught = "Not planned",
    jotted = "Inbox",
  })
  T.eq("org: the agenda floats", vim.api.nvim_win_get_config(0).relative, "editor")
  local function short()
    return vim.api.nvim_buf_line_count(0) + 1 - vim.api.nvim_win_get_height(0)
  end
  local function fitted()
    vim.wait(1000, function()
      return short() == 0
    end)
    return short()
  end
  local opened = fitted()
  vim.bo.modifiable = true
  vim.api.nvim_buf_set_lines(0, -1, -1, false, { "late", "late", "late" })
  vim.bo.modifiable = false
  T.eq("org: as tall as its blocks, also those drawn later", { opened, fitted() }, { 0, 0 })
  vim.fn.search("TODO loose")
  require("dotfiles.org.window").open_item()
  T.eq("org: Enter closes the float and opens the item under it", {
    vim.api.nvim_win_get_config(0).relative,
    vim.fs.basename(vim.api.nvim_buf_get_name(0)),
    vim.api.nvim_get_current_line(),
  }, { "", "tasks.org", "* TODO loose" })
  vim.cmd("silent! %bwipeout!")
end)

local function loaded(paths)
  local files = require("orgmode.files"):new({ paths = paths })
  files:load():wait(5000)
  return files
end

T.case("what is dated in a year", function()
  local root = T.dir({
    ["a.org"] = {
      "* birthday <1990-04-12 +1y>",
      "* gym <2027-01-04 07:00 +1w>",
      "* trip <2027-01-30>--<2027-02-01>",
      "* typo <2027-06-10 +0y>",
      "* rent",
      "  <2027-11-05 +1m>",
      "* TODO paper :uni:",
      "  DEADLINE: <2027-03-15>",
      "* DONE sent",
      "  SCHEDULED: <2027-03-16>",
      "* later",
      "  <2028-05-01 +1y>",
    },
    ["archive/old.org"] = { "* old <2027-06-01>" },
  })
  local files = loaded({ root .. "/*.org" })
  local found = require("dotfiles.org.events").of(2027, files:all())
  T.eq(
    "org: a year has yearly and monthly repeats and ranges, no weekly or done ones",
    vim.tbl_map(function(event)
      return event.key .. " " .. event.title
    end, found),
    {
      "2027-01-30 trip",
      "2027-01-31 trip",
      "2027-02-01 trip",
      "2027-03-15 paper",
      "2027-04-12 birthday",
      "2027-06-10 typo",
      "2027-11-05 rent",
      "2027-12-05 rent",
    }
  )
end)

local function dated(month, day, fields)
  return vim.tbl_extend("force", {
    key = ("2027-%02d-%02d"):format(month, day),
    month = month,
    day = day,
    category = "a",
    title = "x",
    tags = {},
  }, fields or {})
end

local function marked(view, group)
  local found = {}
  for _, mark in ipairs(view.marks) do
    local line, from, to, name = unpack(mark)
    if name == group then
      found[#found + 1] = view.lines[line + 1]:sub(from + 1, to)
    end
  end
  return vim.tbl_map(vim.trim, found)
end

T.case("the year's drawing", function()
  local year = require("dotfiles.org.year")
  local category = require("dotfiles.org.category")
  local view = year.layout(2027, {
    dated(3, 15, { todo = "TODO", tags = { "uni" }, deadline = true }),
    dated(4, 12, { title = "birthday" }),
  }, 90, "2027-04-13")
  T.eq("org: the grid marks today", marked(view, "OrgYearToday"), { "13" })
  T.eq("org: and a deadline apart from events", marked(view, "OrgYearDeadline"), { "15" })
  T.eq(
    "org: and each event's day in its category's color",
    marked(view, category.group("a", "OrgCategoryDay")),
    { "12" }
  )
  T.eq("org: the list colors the state and the tags, as a file does", {
    marked(view, "@org.keyword.todo"),
    marked(view, "@org.tag"),
  }, { { "TODO" }, { ":uni:" } })
  T.eq("org: and lists them by month", vim.tbl_contains(view.lines, "   12 Mon  a: birthday"), true)
  T.eq("org: a narrow window stacks the months", #year.layout(2027, {}, 30, "").lines > 80, true)

  local locale = os.setlocale(nil, "time")
  if os.setlocale("pt_BR.UTF-8", "time") then
    local titles = year.layout(2027, {}, 90, "").lines[4]
    os.setlocale(locale, "time")
    T.eq(
      "org: a month name with an accent keeps the columns",
      vim.api.nvim_strwidth(titles:match("^(.-)abril") or ""),
      77
    )
  end
end)

T.case("the year calendar", function()
  local root = T.dir({ ["a.org"] = { "* birthday <1990-04-12 +1y>" } })
  local orgmode = require("orgmode")
  T.stub(orgmode.instance(), "files", loaded({ root .. "/*.org" }))
  local year = require("dotfiles.org.year")
  year.open(2027)
  local calendar = vim.api.nvim_get_current_win()
  T.eq("org: the calendar floats", vim.api.nvim_win_get_config(0).relative, "editor")
  vim.cmd("wincmd p")
  year.open(2028)
  T.eq("org: opening it again goes back to the one open", {
    vim.api.nvim_get_current_win() == calendar,
    vim.trim(vim.api.nvim_buf_get_lines(0, 0, 1, false)[1]),
  }, { true, "2027" })
  year.shift(0)
  local col = vim.api.nvim_win_get_cursor(0)[2]
  T.eq(
    "org: this year opens on today",
    vim.api.nvim_get_current_line():sub(col + 1, col + 2),
    os.date("%e")
  )
  year.shift(2028 - tonumber(os.date("%Y")))
  T.eq("org: another year", vim.trim(vim.api.nvim_buf_get_lines(0, 0, 1, false)[1]), "2028")
  vim.fn.search("a: birthday")
  year.open_item()
  T.eq("org: Enter opens the event under the calendar", {
    vim.api.nvim_win_get_config(0).relative,
    vim.api.nvim_get_current_line(),
  }, { "", "* birthday <1990-04-12 +1y>" })

  T.stub(require("config.settings").org, "dir", root)
  T.stub(vim.fn, "confirm", function()
    return 1
  end)
  year.open(2027)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  vim.fn.search([[\<10\>]])
  vim.b.org_capture_window_id = nil
  year.open_item()
  vim.wait(5000, function()
    return vim.b.org_capture_window_id ~= nil
  end)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  vim.api.nvim_buf_set_lines(0, row - 1, row, false, { "* dentist" })
  orgmode.instance().capture:refile()
  local path = root .. "/calendar.org"
  local function saved()
    return vim.fn.filereadable(path) == 1 and vim.fn.readfile(path) or {}
  end
  vim.wait(5000, function()
    return #saved() > 0
  end)
  T.eq("org: Enter on an empty day captures an event on it", {
    vim.tbl_contains(saved(), "* dentist"),
    vim.iter(saved()):any(function(line)
      return vim.trim(line) == "<2027-01-10 Sun>"
    end),
  }, { true, true })
  vim.cmd("silent! %bwipeout!")
end)

T.case("category colors", function()
  local category = require("dotfiles.org.category")
  T.eq("org: a category keeps its color", category.group("niver"), category.group("niver"))
  T.eq("org: and others differ", category.group("niver") ~= category.group("tasks"), true)
  T.eq("org: every color exists", {
    vim.fn.hlexists(category.group("niver")),
    vim.fn.hlexists(category.group("tasks", "OrgCategoryDay")),
  }, { 1, 1 })
  local line = "  niver:       Ana"
  local from, to, name = category.span(line)
  T.eq("org: the agenda's category column", { line:sub(from + 1, to), name }, { "niver", "niver" })
  T.eq("org: a day or a header has none", {
    category.span("Monday     28 December 2026"),
    category.span("  Next 7 days"),
  }, {})

  category.setup()
  T.stub(vim.o, "termguicolors", true)
  vim.cmd("enew!")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { line })
  local function color(col)
    vim.cmd("redraw!")
    local at = vim.fn.screenpos(0, 1, col)
    return vim.fn.screenattr(at.row, at.col)
  end
  local plain = color(from + 1)
  vim.bo.filetype = "orgagenda"
  T.eq("org: the agenda paints the category, and only it", {
    color(from + 1) ~= plain,
    color(#line) == plain,
  }, { true, true })
  vim.cmd("silent! %bwipeout!")
end)

T.case("archiving", function()
  local root = T.dir({ ["tasks.org"] = { "* TODO keep", "* DONE old" } })
  T.stub(require("config.settings").org, "dir", root)
  local archive = T.config("plugins/org.lua")[1].opts().org_archive_location
  local orgmode = require("orgmode")
  T.stub(require("orgmode.config").opts, "org_archive_location", archive)
  vim.cmd.edit(root .. "/tasks.org")
  orgmode.instance().files:load(true):wait(5000)
  vim.api.nvim_win_set_cursor(0, { 2, 0 })
  orgmode.action("org_mappings.archive")
  local target = root .. "/archive/tasks.org"
  local function archived()
    return vim.fn.filereadable(target) == 1
      and vim.tbl_contains(vim.fn.readfile(target), "* DONE old")
  end
  vim.wait(5000, archived)
  T.eq("org: ,$ archives into archive/, as a .org file the pickers see", archived(), true)
  local agenda = require("orgmode.files"):new({ paths = require("dotfiles.org.folder").agenda() })
  agenda:load():wait(5000)
  local listed = vim.tbl_map(function(file)
    return vim.fs.basename(file.filename)
  end, agenda:all())
  T.eq("org: and out of the agenda", listed, { "tasks.org" })
  vim.cmd("silent! %bwipeout!")
end)

T.case("a note on a subject", function()
  local root = vim.uv.fs_realpath(T.dir())
  T.stub(require("config.settings").org, "dir", root)
  local answer
  T.stub(vim.ui, "input", function(_, done)
    done(answer)
  end)
  T.stub(vim.fn, "confirm", function()
    return 1
  end)
  local notes = require("dotfiles.org.notes")
  local orgmode = require("orgmode")
  local function note(subject, title)
    answer = subject
    vim.b.org_capture_window_id = nil
    notes.capture()
    local opened = vim.wait(5000, function()
      return vim.b.org_capture_window_id ~= nil
    end)
    if not opened then
      return
    end
    local row = vim.api.nvim_win_get_cursor(0)[1]
    vim.api.nvim_buf_set_lines(0, row - 1, row, false, { "* " .. title })
    orgmode.instance().capture:refile()
    local path = root .. "/notes/" .. subject:gsub("%.org$", "") .. ".org"
    vim.wait(5000, function()
      return vim.fn.filereadable(path) == 1
        and vim.tbl_contains(vim.fn.readfile(path), "* " .. title)
    end)
    vim.cmd("silent! %bwipeout!")
  end
  note("calculus", "limits")
  note("math/algebra", "matrices")
  note("calculus", "derivatives")
  note("calculus.org", "integrals")
  local function titles(subject)
    local path = root .. "/notes/" .. subject .. ".org"
    return vim.tbl_filter(function(line)
      return vim.startswith(line, "* ")
    end, vim.fn.filereadable(path) == 1 and vim.fn.readfile(path) or {})
  end
  T.eq("org: each subject has its file, asked every time", {
    titles("calculus"),
    titles("math/algebra"),
  }, { { "* limits", "* derivatives", "* integrals" }, { "* matrices" } })
  T.eq("org: the subjects complete", notes.complete("m"), { "math/algebra" })
  answer = "  "
  vim.b.org_capture_window_id = nil
  notes.capture()
  vim.wait(300)
  T.eq("org: no subject, no capture", vim.b.org_capture_window_id, nil)
end)

T.case("backlinks", function()
  local root = T.dir({
    ["a.org"] = {
      ":PROPERTIES:",
      ":ID: of-the-file",
      ":END:",
      "#+title: a",
      "* linked",
      ":PROPERTIES:",
      ":ID: of-the-heading",
      ":END:",
      "** child",
      "* plain",
    },
    ["b.org"] = { "* alone" },
  })
  local links = require("dotfiles.org.links")
  local searched, told
  T.stub(require("dotfiles.org.folder"), "pick", function(source, opts)
    searched = { source, opts.search, opts.glob }
  end)
  T.stub(vim, "notify", function(message)
    told = message
  end)
  vim.cmd.edit(root .. "/a.org")
  local function at(row)
    vim.api.nvim_win_set_cursor(0, { row, 0 })
    return links.id()
  end
  T.eq("org: the heading's ID, its parent's, else the file's", {
    at(5),
    at(9),
    at(10),
  }, { "of-the-heading", "of-the-heading", "of-the-file" })
  at(5)
  links.backlinks()
  T.eq("org: ,lb greps the links to it", searched, { "grep", "id:of-the-heading", "*.org" })
  searched = nil
  vim.cmd.edit(root .. "/b.org")
  links.backlinks()
  T.eq("org: with no ID nothing is searched, and it says why", {
    searched,
    told and told:find(",ls", 1, true) ~= nil,
  }, { nil, true })
  vim.cmd("silent! %bwipeout!")
end)

T.case("names of the , keys", function()
  local named = {}
  T.stub(require("which-key"), "add", function(spec)
    for _, item in ipairs(spec) do
      named[item[1]:gsub("<localleader>", ",")] = true
    end
  end)
  vim.cmd.edit(vim.fn.tempname() .. ".org")
  local unnamed = {}
  for _, map in ipairs(vim.api.nvim_buf_get_keymap(0, "n")) do
    local prefix = map.lhs:match("^(,.).")
    if prefix and prefix ~= ",d" and not named[prefix] then
      unnamed[#unnamed + 1] = map.lhs
    end
  end
  T.eq("org: every group of , keys has a name", unnamed, {})

  local ui = vim.iter(T.config("plugins/ui.lua")):find(function(spec)
    return spec[1] == "folke/which-key.nvim"
  end)
  local function label(lhs)
    local entry = vim.iter(ui.opts.spec):find(function(item)
      return item[1] == lhs
    end)
    return entry.group()
  end
  for filetype, want in pairs({
    org = { "date type", "set tags" },
    orgagenda = { "date type", "set tags" },
    lua = { "debug", "tests" },
  }) do
    vim.cmd("enew!")
    vim.bo.filetype = filetype
    T.eq(
      "org: the ,d and ,t labels in " .. filetype,
      { label("<localleader>d"), label("<localleader>t") },
      want
    )
  end
end)

T.case("the Org folder", function()
  local org = require("dotfiles.org.folder")
  local picked, warned = {}, nil
  T.stub(vim, "notify", function(message)
    warned = message
  end)
  T.stub(Snacks, "picker", {
    grep = function(opts)
      picked[#picked + 1] = opts
    end,
  })
  local here = T.dir({})
  T.stub(require("config.settings").org, "dir", here .. "/missing")
  org.pick("grep", { glob = "*.org" })
  T.eq("org: with no folder yet it picks nothing and says how", {
    #picked,
    warned and warned:find("Space n c", 1, true) ~= nil,
  }, { 0, true })
  require("config.settings").org.dir = here
  org.pick("grep", { glob = "*.org" })
  T.eq("org: with the folder it picks there", picked, { { glob = "*.org", cwd = here } })
end)

T.case("block jumps", function()
  local org = require("dotfiles.org.blocks")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_current_buf(buf)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    "* Heading",
    "#+begin_src bash",
    "echo a",
    "#+end_src",
    "  #+BEGIN_QUOTE",
    "said",
    "#+end_quote",
    "#+begin_example",
    "x",
    "#+end_example",
  })
  local function row()
    return vim.api.nvim_win_get_cursor(0)[1]
  end
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  -- why: an earlier case's :normal leaves a count behind, which a jump without one reads
  vim.cmd("normal! \27")
  org.jump_block(true)
  T.eq("org: ]k goes to the next block's begin line", row(), 2)
  org.jump_block(true)
  T.eq("org: also an indented, upper-case one", row(), 5)
  org.jump_block(false)
  T.eq("org: [k goes back", row(), 2)
  org.jump_block(true, 2)
  T.eq("org: a count skips blocks", row(), 8)
  org.jump_block(true)
  T.eq("org: past the last block it stays", row(), 8)
end)

T.case("math drawn in the text", function()
  vim.cmd.edit(vim.fn.tempname() .. ".org")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "* Heading",
    "In a line $E=mc^2$ and \\(a+b\\).",
    "",
    "\\[ \\int_0^1 x\\,dx \\]",
    "",
    "\\begin{equation}",
    "x=1",
    "\\end{equation}",
  })
  local found = {}
  Snacks.image.doc.find(0, function(matches)
    found = matches
  end)
  vim.wait(2000, function()
    return #found > 0
  end)
  T.eq("org: every formula is an image", #found, 4)
  T.eq("org: a formula is drawn by LaTeX", found[1] and found[1].lang, "latex")
end)

T.case("LaTeX header lines of an Org file", function()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].filetype = "org"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    "#+LATEX_HEADER: \\usepackage{physics, siunitx}",
    "#+latex_header_extra: \\usepackage[T1]{fontenc}",
    "#+LATEX_HEADER: \\newcommand{\\R}{\\mathbb{R}}",
    "text",
  })
  local packages, rest = require("dotfiles.org.math").split(buf)
  T.eq("org: packages of the header lines", packages, { "physics", "siunitx", "fontenc" })
  T.eq("org: other header lines", rest, { "\\newcommand{\\R}{\\mathbb{R}}" })
  require("dotfiles.org.math").setup()
  T.eq("org: Snacks reads the packages", Snacks.image.doc.get_packages(buf), packages)
  T.eq("org: Snacks reads the rest", Snacks.image.doc.get_header(buf), "\n" .. rest[1])
end)

T.case("LaTeX header commands that need a package", function()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    "#+LATEX_HEADER: \\usetikzlibrary{positioning}",
    "#+LATEX_HEADER: \\pgfplotsset{compat=newest}",
  })
  local packages = require("dotfiles.org.math").split(buf)
  T.eq("org: the header's commands load their package", packages, { "tikz", "pgfplots" })
end)

T.case("a presentation draws its own formulas", function()
  require("dotfiles.org.math").setup()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].filetype = "org"
  Snacks.image.doc._attach(buf)
  T.eq("org: Snacks leaves a presentation buffer alone", vim.b[buf].snacks_image_attached, nil)
end)

T.case("a diagram looks like the text, not like a formula", function()
  require("dotfiles.org.math").setup()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].filetype = "org"
  local function document(content)
    local img = { content = content, ext = "math.tex" }
    Snacks.image.doc.transforms.latex(img, { buf = buf })
    return img.content
  end
  local text = "\\color[HTML]{" .. require("dotfiles.ui.palette").get().fg:upper():sub(2) .. "}"
  local diagram = document("\\begin{tikzpicture}\n\\node {a};\n\\end{tikzpicture}")
  T.eq("org: a diagram has the text's color", diagram:find(text, 1, true) ~= nil, true)
  T.eq(
    "org: a diagram has a sans font",
    diagram:find("\\fontfamily{phv}\\small", 1, true) ~= nil,
    true
  )
  local formula = document("\\begin{equation}\nx\n\\end{equation}")
  T.eq("org: a formula keeps its own font", formula:find("\\fontfamily", 1, true) ~= nil, false)
end)

T.case("the formula cache", function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir .. "/sub", "p")
  vim.fn.writefile({ "x" }, dir .. "/a.png")
  vim.fn.writefile({ "x" }, dir .. "/b-content.math.tex")
  T.eq("org: clearing removes every picture", require("dotfiles.org.math").clear_cache(dir), 2)
  T.eq("org: and leaves folders", vim.fn.isdirectory(dir .. "/sub"), 1)
  T.eq("org: and nothing else is there", vim.fn.glob(dir .. "/*.*", false, true), {})
end)

T.case("a formula becomes a picture", function()
  for _, tool in ipairs({ "pdflatex", "magick", "gs" }) do
    if vim.fn.executable(tool) == 0 then
      T.skip("org: a formula is rendered", tool .. " not installed")
      return
    end
  end
  vim.cmd.edit(vim.fn.tempname() .. ".org")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "#+LATEX_HEADER: \\usepackage{physics}",
    "A formula $\\qty(a+b)$ in the text.",
  })
  local found = {}
  Snacks.image.doc.find(0, function(matches)
    found = matches
  end)
  vim.wait(2000, function()
    return #found > 0
  end)
  local convert = Snacks.image.convert.convert({ src = found[1].src })
  convert:run()
  vim.wait(60000, function()
    return convert:done()
  end)
  T.eq("org: LaTeX and ImageMagick draw it, a header package included", convert:ready(), true)
  T.eq("org: into a picture", vim.fn.filereadable(convert.file), 1)
end)

T.done()
