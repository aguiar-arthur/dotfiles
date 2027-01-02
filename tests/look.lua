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
  local statusline = require("dotfiles.ui.statusline")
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
  local statusline = require("dotfiles.ui.statusline")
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

T.case("icons", function()
  local icons = require("dotfiles.ui.icons")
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
  local windows = require("dotfiles.ui.windows")
  vim.cmd("silent! tabonly | silent! only | edit " .. root .. "/a.lua")
  local win = vim.api.nvim_get_current_win()
  T.eq("winbar: a file window gets the symbol path", vim.wo[win].winbar, "%{%v:lua.dropbar()%}")
  T.eq("winbar: dropbar may take a file window", windows.wants_bar(0, win), true)
  vim.wo[win].winbar = "custom"
  T.eq("winbar: but not one whose bar someone else set", windows.wants_bar(0, win), false)
  vim.wo[win].winbar = ""
  vim.cmd("split | terminal")
  T.eq("winbar: nor a terminal", windows.wants_bar(0, vim.api.nvim_get_current_win()), false)
  vim.cmd("bwipeout!")
end)

local THEMES = {
  { "dracula", "dark" },
  { "dracula-soft", "dark" },
  { "default", "dark" },
  { "default", "light" },
  { "catppuccin", "dark" },
  { "catppuccin", "light" },
  { "habamax", "dark" },
  { "retrobox", "dark" },
  { "retrobox", "light" },
  { "morning", "light" },
  { "quiet", "light" },
  { "darkblue", "dark" },
  { "everforest", "dark" },
  { "everforest", "light" },
  { "solarized-osaka", "dark" },
}

local function each_theme(check)
  for _, theme in ipairs(THEMES) do
    vim.o.background = theme[2]
    vim.cmd.colorscheme(theme[1])
    check(table.concat(theme, " "), require("dotfiles.ui.palette").get())
  end
  vim.o.background = "dark"
  vim.cmd.colorscheme("dracula")
end

local function hex(group, attribute)
  local color = vim.api.nvim_get_hl(0, { name = group, link = false })[attribute]
  return color and ("#%06x"):format(color)
end

T.case("the theme's overrides", function()
  local colors = require("dotfiles.ui.palette").refresh()
  local ok, overrides = pcall(require("dotfiles.ui.theme").overrides, colors)
  T.eq("theme: no group is set by two subjects", ok, true)
  T.eq(
    "theme: a modified file is cyan, as gitsigns' change",
    overrides.SnacksPickerGitStatusModified.fg,
    colors.cyan
  )
end)

T.case("the palette of Dracula", function()
  vim.cmd.colorscheme("dracula")
  local want, got = require("dracula.palette"), require("dotfiles.ui.palette").get()
  local names =
    { "bg", "fg", "comment", "red", "orange", "yellow", "green", "cyan", "purple", "pink" }
  for _, name in ipairs(names) do
    T.eq("palette: Dracula's own " .. name, got[name], want[name]:lower())
  end
end)

T.case("every theme gets our colors, readable", function()
  local oklch, palette = require("dotfiles.ui.oklch"), require("dotfiles.ui.palette")
  local overrides = require("dotfiles.ui.theme").overrides
  each_theme(function(theme, colors)
    for group, spec in pairs(overrides(colors)) do
      if not spec.link then
        T.eq(theme .. ": " .. group, { hex(group, "fg"), hex(group, "bg") }, { spec.fg, spec.bg })
      end
      local quiet = group == "DiffDelete" or spec.fg == colors.selection
      quiet = quiet or spec.fg == colors.guide or spec.fg == colors.black
      if spec.fg and not quiet then
        local muted = spec.fg == colors.comment
        local least = muted and palette.MUTED_CONTRAST or palette.TEXT_CONTRAST
        local contrast = oklch.contrast(spec.fg, spec.bg or colors.bg)
        T.eq(("%s: %s reads (%.1f)"):format(theme, group, contrast), contrast >= least, true)
      end
    end
    for _, group in ipairs({ "DiffAdd", "DiffChange", "DiffDelete", "DiffText", "DiffTextAdd" }) do
      local contrast = oklch.contrast(colors.fg, hex(group, "bg"))
      T.eq(("%s: text on %s reads (%.1f)"):format(theme, group, contrast), contrast >= 4.5, true)
    end
    local hue = oklch.from_hex(hex("DiffAdd", "bg")).h
    T.eq(("%s: an added line is green (%d)"):format(theme, hue), hue > 100 and hue < 175, true)
    T.eq(theme .. ": terminals have all 16 colors", vim.g.terminal_color_15 ~= nil, true)
  end)
end)

T.case("a transparent background", function()
  local settings = require("config.settings")
  local editor = { "Normal", "NormalNC", "SignColumn", "WinBar", "UserMessageBorder" }
  local function painted()
    return vim.tbl_filter(function(group)
      return hex(group, "bg") ~= nil
    end, editor)
  end
  vim.cmd.colorscheme("solarized-osaka")
  T.eq("transparent: a theme that asks for it gets it", painted(), {})
  T.eq("transparent: floats stay solid", hex("NormalFloat", "bg") ~= nil, true)
  T.eq("transparent: slides stay solid", hex("OrgPresentNormal", "bg") ~= nil, true)
  T.stub(settings, "transparent", true)
  vim.cmd.colorscheme("dracula")
  T.eq("transparent: the setting asks it of any theme", painted(), {})
  T.eq(
    "transparent: the palette keeps the theme's background",
    require("dotfiles.ui.palette").get().bg,
    require("dracula.palette").bg:lower()
  )
  settings.transparent = false
  vim.cmd.colorscheme("dracula")
  T.eq("transparent: and back", hex("Normal", "bg"), require("dracula.palette").bg:lower())
end)

T.case("a theme takes nothing from the one before", function()
  local palette = require("dotfiles.ui.palette")
  vim.cmd.colorscheme("habamax")
  local first = vim.deepcopy(palette.get())
  vim.cmd.colorscheme("dracula")
  vim.cmd.colorscheme("habamax")
  T.eq("palette: the same after Dracula", palette.get(), first)
  local function terminal()
    local colors = {}
    for slot = 0, 15 do
      colors[slot + 1] = vim.g["terminal_color_" .. slot]
    end
    return colors
  end
  vim.cmd.colorscheme("default")
  local plain = terminal()
  vim.cmd.colorscheme("dracula")
  vim.cmd.colorscheme("default")
  T.eq("terminal: the same colors after Dracula", terminal(), plain)
  vim.cmd.colorscheme("dracula")
end)

T.case("plugins with colors of their own follow the theme", function()
  require("lazy").load({ plugins = { "neotest", "mason.nvim", "orgmode", "sniprun" } })
  require("mason.ui.colors")
  each_theme(function(theme, colors)
    T.eq(theme .. ": neotest", hex("NeotestPassed", "fg"), colors.green)
    T.eq(theme .. ": Mason", hex("MasonHeader", "bg"), colors.purple)
    T.eq(theme .. ": NEXT in Org", hex("@org.keyword.face.NEXT", "fg"), colors.orange)
    T.eq(theme .. ": a block's output", hex("SniprunVirtualTextOk", "fg"), colors.fg)
    T.eq(theme .. ": formulas are text", Snacks.util.color("SnacksImageMath"), colors.fg)
    local css = require("dotfiles.markdown.preview").css()
    T.eq(theme .. ": the Markdown preview", css:find(colors.bg, 1, true) ~= nil, true)
    T.eq(theme .. ": every color of the preview is filled", css:find("{%l+}"), nil)
  end)
end)

T.case("no color is written by hand", function()
  local config = vim.fn.stdpath("config")
  for _, file in ipairs(vim.fn.globpath(config, "**/*.lua", false, true)) do
    for number, line in ipairs(vim.fn.readfile(file)) do
      if line:find("#%x%x%x%x%x%x%f[%X]") then
        T.eq("a fixed color in " .. file:sub(#config + 2) .. ":" .. number, line, nil)
      end
    end
  end
end)

T.case("delta shows the diff colors of Neovim in Dracula", function()
  vim.cmd.colorscheme("dracula")
  local config = table.concat(vim.fn.readfile(vim.env.DOT .. "/config/git/config"), "\n")
  local palette = require("dotfiles.ui.palette")
  local colors = palette.get()
  for style, color in pairs({
    ["minus-style"] = palette.tint(colors, colors.red, 1),
    ["minus-emph-style"] = palette.tint(colors, colors.red, 1.8),
    ["plus-style"] = palette.tint(colors, colors.green, 1),
    ["plus-emph-style"] = palette.tint(colors, colors.green, 1.8),
  }) do
    T.eq("delta: " .. style, config:match("\t" .. vim.pesc(style) .. ' = syntax "(#%x+)"'), color)
  end
end)

T.case("which windows are files", function()
  local windows = require("dotfiles.ui.windows")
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
  local windows = require("dotfiles.ui.windows")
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
