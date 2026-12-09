local T = dofile(vim.env.DOT .. "/tests/lib.lua")

local root = T.dir({
  ["a.lua"] = { "local function greet()", "  return 1", "end" },
  ["b.txt"] = { "plain" },
})

local function draw(text, opts)
  return vim.api.nvim_eval_statusline(text, vim.tbl_extend("force", { maxwidth = 300 }, opts or {}))
end

T.case("the statusline", function()
  require("lazy").load({ plugins = { "mini.statusline" } })
  local statusline = require("dotfiles.statusline")
  vim.cmd("edit " .. root .. "/b.txt")
  T.stub(vim.lsp, "get_clients", function()
    return { { name = "lua_ls" }, { name = "rumdl" } }
  end)
  T.eq(
    "statusline: the servers follow an icon, not 'LSP:'",
    statusline.servers(0),
    "󰒋 lua_ls rumdl"
  )
  T.stub(vim.fn, "reg_recording", function()
    return "q"
  end)
  T.eq("statusline: a macro being recorded shows its register", statusline.recording(), "󰑋 @q")
  local line = statusline.active()
  T.eq("statusline: it shows the macro too", line:find("@q", 1, true) ~= nil, true)
  T.eq(
    "statusline: the gap after it is back in the dark section color",
    line:match("@q.-%%#([%w]+)#%%<"),
    "MiniStatuslineDevinfo"
  )
  T.eq(
    "statusline: the mode block has round caps",
    line:find("ModeNormalCap#\u{E0B6}", 1, true) ~= nil,
    true
  )
  vim.cmd.colorscheme(vim.g.colors_name)
  local cap = vim.api.nvim_get_hl(0, { name = "MiniStatuslineModeNormalCap" })
  local mode = vim.api.nvim_get_hl(0, { name = "MiniStatuslineModeNormal", link = false })
  T.eq("statusline: a new colorscheme redraws the caps in the mode's color", cap.fg, mode.bg)
end)

T.case("the statusline's file and position", function()
  require("lazy").load({ plugins = { "mini.statusline" } })
  local statusline = require("dotfiles.statusline")
  vim.cmd("silent! tabonly | silent! only | edit " .. root .. "/a.lua")
  local icon = require("mini.icons").get("filetype", "lua")
  T.eq(
    "statusline: a plain utf-8 unix file shows only its type",
    statusline.fileinfo(),
    icon .. " lua"
  )
  vim.bo.fileformat = "dos"
  T.eq("statusline: an unusual format is named", statusline.fileinfo(), icon .. " lua dos")
  vim.bo.fileformat = "unix"
  vim.b.gitsigns_status = ""
  T.eq("statusline: a file with no change shows no diff", statusline.diff(), "")
  vim.b.gitsigns_status = "+1"
  T.eq("statusline: a change shows", statusline.diff():find("+1", 1, true) ~= nil, true)
  vim.b.gitsigns_status = nil
  vim.api.nvim_win_set_cursor(0, { 2, 2 })
  T.eq(
    "statusline: the position reads line:column and how far down",
    draw(statusline.LOCATION).str,
    "2:3 66%"
  )
end)

T.case("the tab line", function()
  local tabline = require("dotfiles.tabline")
  vim.cmd("silent! tabonly | edit " .. root .. "/a.lua")
  vim.cmd("tabnew " .. root .. "/b.txt")
  local current = vim.api.nvim_get_current_tabpage()
  local text = tabline.render()
  T.eq(
    "tab line: the current tab is a pill",
    text:find("%#UserTabSelCap#\u{E0B6}", 1, true) ~= nil,
    true
  )
  local icon = require("mini.icons").get("file", "a.lua")
  T.eq(
    "tab line: a tab shows its file's icon",
    draw(text, { use_tabline = true }).str:find(icon .. " a.lua", 1, true) ~= nil,
    true
  )
  vim.t[current].review = true
  T.eq(
    "tab line: a review is a pill of its own color",
    tabline.render():find("%#UserTabReviewSelCap#", 1, true) ~= nil,
    true
  )
  vim.t[current].review = nil
  vim.cmd("silent! tabonly")
end)

T.case("icons", function()
  local icons = require("dotfiles.icons")
  T.eq(
    "icons: a diagnostic's prefix is its severity's sign",
    icons.diagnostic({ severity = vim.diagnostic.severity.WARN }),
    "▲"
  )
  local ctx = { kind = "Function", kind_icon = "?", kind_hl = "BlinkCmpKind", icon_gap = " " }
  local icon, hl = require("mini.icons").get("lsp", "Function")
  T.eq(
    "icons: completion takes mini.icons' icon and color",
    { icons.kind(ctx), icons.kind_hl(ctx) },
    { icon .. " ", hl }
  )
  T.eq(
    "icons: the icon's color outranks the cursorline",
    icons.kind_icon_hl(ctx)[1].priority > 10000,
    true
  )
end)

T.case("the symbol bar", function()
  local windows = require("dotfiles.windows")
  vim.cmd("silent! tabonly | silent! only | edit " .. root .. "/a.lua")
  local win = vim.api.nvim_get_current_win()
  T.eq("winbar: dropbar is loaded with a file", package.loaded["dropbar"] ~= nil, true)
  T.eq("winbar: a file window gets the symbol path", vim.wo[win].winbar, "%{%v:lua.dropbar()%}")
  vim.api.nvim_win_set_cursor(win, { 2, 2 })
  -- why: the bar takes 1.5 s here after the file opens, more on a CI runner with lua_ls loading
  local drawn = vim.wait(10000, function()
    vim.cmd("redraw")
    local bar = draw(vim.wo[win].winbar, { winid = win, use_winbar = true }).str
    return bar:find("a.lua", 1, true) ~= nil and bar:find("greet", 1, true) ~= nil
  end, 50)
  T.eq("winbar: it draws the file and the function under the cursor", drawn, true)
  T.eq("winbar: dropbar may take a file window", windows.wants_bar(0, win), true)
  vim.wo[win].winbar = "custom"
  T.eq("winbar: but not one whose bar someone else set", windows.wants_bar(0, win), false)
  vim.wo[win].winbar = ""
  vim.cmd("split | terminal")
  T.eq("winbar: nor a terminal", windows.wants_bar(0, vim.api.nvim_get_current_win()), false)
  vim.cmd("bwipeout!")
  vim.t.review = true
  T.eq("winbar: nor a review's window", windows.wants_bar(0, win), false)
  windows.bar(win)
  T.eq("winbar: and a review takes the symbol bar away", vim.wo[win].winbar, "")
  vim.t.review = nil
end)

T.case("the theme's overrides", function()
  local colors = require("dracula").colors()
  local ok, overrides = pcall(require("dotfiles.theme").overrides, colors)
  T.eq("theme: no group is set by two subjects", ok, true)
  T.eq(
    "theme: a modified file is cyan, as gitsigns' change",
    overrides.SnacksPickerGitStatusModified.fg,
    colors.cyan
  )
  T.eq(
    "theme: the colorscheme took them",
    vim.api.nvim_get_hl(0, { name = "UserTabSel" }).bg ~= nil,
    true
  )
end)

T.case("which windows are files", function()
  local windows = require("dotfiles.windows")
  vim.cmd("silent! tabonly | silent! only | edit " .. root .. "/b.txt")
  local win = vim.api.nvim_get_current_win()
  local float = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), false, {
    relative = "editor",
    row = 1,
    col = 1,
    width = 5,
    height = 1,
  })
  T.eq("windows: a file is a file window, a float is neither", {
    windows.file_window(win),
    windows.floating(win),
    windows.file_window(float),
    windows.floating(float),
  }, { true, false, false, true })
  vim.api.nvim_win_close(float, true)
  vim.cmd("split | terminal")
  T.eq(
    "windows: a terminal is no file window",
    windows.file_window(vim.api.nvim_get_current_win()),
    false
  )
  vim.cmd("bwipeout!")
end)

T.case("the : line keeps the editor's color", function()
  local windows = require("dotfiles.windows")
  vim.cmd("silent! tabonly | silent! only | enew")
  local win = vim.api.nvim_get_current_win()
  vim.wo[win].winhighlight = "Normal:MsgArea,Search:"
  windows.message_area(win, "cmd")
  T.eq(
    "ui2: an inactive : line maps NormalNC too",
    vim.wo[win].winhighlight,
    "Normal:MsgArea,Search:,NormalNC:MsgArea"
  )
  windows.message_area(win, "cmd")
  T.eq("ui2: and only once", vim.wo[win].winhighlight, "Normal:MsgArea,Search:,NormalNC:MsgArea")
  vim.wo[win].winhighlight = "Search:"
  windows.message_area(win, "msg")
  T.eq(
    "ui2: a message floats on the editor's color, its border too",
    vim.wo[win].winhighlight,
    "Search:,NormalFloat:Normal,FloatBorder:UserMessageBorder"
  )
  T.eq("ui2: and lets the code show through", vim.wo[win].winblend, windows.MESSAGE_BLEND)
end)

T.done()
