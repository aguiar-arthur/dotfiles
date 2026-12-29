local palette = require("dotfiles.ui.palette")

local M = {}

local BACKGROUNDS = { "Normal", "SignColumn", "FoldColumn", "LineNr", "EndOfBuffer" }

local function editor(colors)
  local bg = not colors.transparent and colors.bg or nil
  local inactive = not colors.transparent and colors.menu or nil
  return {
    NormalNC = { bg = inactive },
    SnacksIndent = { fg = colors.guide },
    SnacksIndentScope = { fg = colors.purple },
    LspInlayHint = { fg = colors.comment, italic = true },
    LspReferenceText = { underline = true, sp = colors.comment },
    LspReferenceRead = { underline = true, sp = colors.comment },
    LspReferenceWrite = { underline = true, sp = colors.orange },
    WinBar = { fg = colors.fg, bg = bg },
    WinBarNC = { fg = colors.comment, bg = inactive },
    UserMessageBorder = { fg = colors.purple, bg = bg },
    DropBarIconUISeparator = { fg = colors.comment },
    DropBarKindDir = { fg = colors.comment },
    DropBarKindFile = { fg = colors.fg, bold = true },
  }
end

local function diff(colors)
  return {
    DiffAdd = { bg = palette.tint(colors, colors.green, 1) },
    DiffDelete = {
      bg = palette.tint(colors, colors.red, 1),
      fg = palette.tint(colors, colors.red, 2),
    },
    DiffChange = { bg = palette.tint(colors, colors.cyan, 0.6) },
    DiffText = { bg = palette.tint(colors, colors.cyan, 1.4), bold = true },
    DiffTextAdd = { bg = palette.tint(colors, colors.green, 1.8), bold = true },
    GitSignsAdd = { fg = colors.green },
    GitSignsChange = { fg = colors.cyan },
    GitSignsDelete = { fg = colors.red },
    SnacksPickerGitStatusModified = { fg = colors.cyan },
    SnacksPickerGitStatusAdded = { fg = colors.green },
    SnacksPickerGitStatusDeleted = { fg = colors.red },
    SnacksPickerGitStatusStaged = { fg = colors.purple },
    SnacksPickerGitStatusRenamed = { fg = colors.pink },
    SnacksPickerGitStatusUnmerged = { fg = colors.red, bold = true },
    SnacksPickerGitStatusUntracked = { fg = colors.comment },
  }
end

local function floats(colors)
  return {
    NormalFloat = { fg = colors.fg, bg = colors.menu },
    FloatBorder = { fg = colors.purple, bg = colors.menu },
    FloatTitle = { fg = colors.bg, bg = colors.purple, bold = true },
    FloatFooter = { fg = colors.comment, bg = colors.menu },
    Pmenu = { fg = colors.fg, bg = colors.menu },
    PmenuSel = { bg = colors.selection, bold = true },
    BlinkCmpMenuBorder = { link = "FloatBorder" },
    BlinkCmpDocBorder = { link = "FloatBorder" },
    BlinkCmpSignatureHelpBorder = { link = "FloatBorder" },
    WhichKeyBorder = { link = "FloatBorder" },
    SnacksPickerBorder = { link = "FloatBorder" },
    SnacksPickerTitle = { link = "FloatTitle" },
    SnacksInputBorder = { link = "FloatBorder" },
    SnacksInputTitle = { link = "FloatTitle" },
    SnacksNotifierInfo = { fg = colors.fg, bg = colors.menu },
    SnacksNotifierBorderInfo = { fg = colors.purple, bg = colors.menu },
    SnacksNotifierTitleInfo = { fg = colors.purple, bg = colors.menu, bold = true },
    SnacksNotifierIconInfo = { fg = colors.purple, bg = colors.menu },
    SnacksNotifierWarn = { fg = colors.fg, bg = colors.menu },
    SnacksNotifierBorderWarn = { fg = colors.yellow, bg = colors.menu },
    SnacksNotifierTitleWarn = { fg = colors.yellow, bg = colors.menu, bold = true },
    SnacksNotifierIconWarn = { fg = colors.yellow, bg = colors.menu },
    SnacksNotifierError = { fg = colors.fg, bg = colors.menu },
    SnacksNotifierBorderError = { fg = colors.red, bg = colors.menu },
    SnacksNotifierTitleError = { fg = colors.red, bg = colors.menu, bold = true },
    SnacksNotifierIconError = { fg = colors.red, bg = colors.menu },
  }
end

local function bars(colors)
  return {
    StatusLine = { fg = colors.fg, bg = colors.menu },
    MiniStatuslineDevinfo = { fg = colors.fg, bg = colors.menu },
    MiniStatuslineFileinfo = { fg = colors.comment, bg = colors.menu },
    MiniStatuslineModeNormal = { fg = colors.bg, bg = colors.purple, bold = true },
    MiniStatuslineModeInsert = { fg = colors.bg, bg = colors.green, bold = true },
    MiniStatuslineModeVisual = { fg = colors.bg, bg = colors.pink, bold = true },
    MiniStatuslineModeReplace = { fg = colors.bg, bg = colors.yellow, bold = true },
    MiniStatuslineModeCommand = { fg = colors.bg, bg = colors.cyan, bold = true },
    MiniStatuslineModeOther = { fg = colors.bg, bg = colors.orange, bold = true },
    TabLineFill = { bg = colors.menu },
    TabLine = { fg = colors.comment, bg = colors.menu },
    TabLineSel = { fg = colors.bg, bg = colors.purple, bold = true },
  }
end

local function org(colors)
  local groups = {
    ["@org.headline.level1"] = { fg = colors.pink, bold = true },
    ["@org.headline.level2"] = { fg = colors.purple, bold = true },
    ["@org.headline.level3"] = { fg = colors.cyan, bold = true },
    ["@org.headline.level4"] = { fg = colors.yellow, bold = true },
    ["@org.headline.level5"] = { fg = colors.orange, bold = true },
    ["@org.headline.level6"] = { fg = colors.comment, bold = true },
    ["@org.headline.level7"] = { fg = colors.pink },
    ["@org.headline.level8"] = { fg = colors.purple },
    ["@org.keyword.todo"] = { fg = colors.red, bold = true },
    ["@org.keyword.done"] = { fg = colors.green, bold = true },
    ["@org.keyword.face.NEXT"] = { fg = colors.orange, bold = true },
    ["@org.keyword.face.WAIT"] = { fg = colors.yellow, bold = true },
    ["@org.keyword.face.CANCELED"] = { fg = colors.comment, bold = true },
    ["@org.priority.highest"] = { fg = colors.red, bold = true },
    ["@org.tag"] = { fg = colors.comment, italic = true },
    ["@org.plan"] = { fg = colors.comment },
    ["@org.timestamp.active"] = { fg = colors.cyan },
    ["@org.timestamp.inactive"] = { fg = colors.comment },
    ["@org.bullet"] = { fg = colors.purple },
    ["@org.checkbox"] = { fg = colors.purple },
    ["@org.checkbox.checked"] = { fg = colors.green },
    ["@org.properties"] = { fg = colors.comment },
    ["@org.properties.name"] = { fg = colors.comment },
    ["@org.drawer"] = { fg = colors.comment },
    ["@org.block"] = { fg = colors.comment },
    ["@org.bold"] = { fg = colors.orange, bold = true },
    ["@org.italic"] = { fg = colors.yellow, italic = true },
    ["@org.code"] = { fg = colors.fg, bg = colors.selection },
    ["@org.verbatim"] = { fg = colors.fg, bg = colors.selection },
    ["@org.hyperlink"] = { fg = colors.cyan, underline = true },
    ["@org.agenda.scheduled"] = { fg = colors.cyan },
    ["@org.agenda.scheduled_past"] = { fg = colors.orange },
    ["@org.agenda.deadline"] = { fg = colors.red },
    ["@org.agenda.today"] = { fg = colors.pink, bold = true },
    ["@org.agenda.header"] = { fg = colors.purple, bold = true },
    ["@org.agenda.separator"] = { fg = colors.selection },
    ["@org.agenda.weekend"] = { fg = colors.comment },
    ["@org.agenda.time_grid"] = { fg = colors.comment },
    OrgYearTitle = { fg = colors.purple, bold = true },
    OrgYearMonth = { fg = colors.pink, bold = true },
    OrgYearWeek = { fg = colors.comment },
    OrgYearDeadline = { fg = colors.bg, bg = colors.red, bold = true },
    OrgYearToday = { fg = colors.bg, bg = colors.pink, bold = true },
  }
  local hues =
    { colors.cyan, colors.green, colors.orange, colors.pink, colors.purple, colors.yellow }
  for i, color in ipairs(hues) do
    groups["OrgCategory" .. i] = { fg = color }
    groups["OrgCategoryDay" .. i] = { fg = colors.bg, bg = color, bold = true }
  end
  return groups
end

local function slides(colors)
  return {
    SniprunVirtualTextOk = { fg = colors.fg, bg = colors.menu },
    SniprunVirtualTextErr = { fg = colors.red, bg = colors.menu },
    SniprunFloatingWinOk = { fg = colors.fg },
    SniprunFloatingWinErr = { fg = colors.red },
    OrgPresentNormal = { fg = colors.fg, bg = colors.bg },
    OrgPresentBigHeading = { fg = colors.purple, bg = colors.bg },
    OrgPresentBigTodo = { fg = colors.yellow, bg = colors.bg },
    OrgPresentBigDone = { fg = colors.green, bg = colors.bg },
    OrgPresentBigOff = { fg = colors.comment, bg = colors.bg },
    OrgPresentDeck = { fg = colors.comment, bg = colors.bg, italic = true },
    OrgPresentTime = { fg = colors.comment, bg = colors.bg },
    OrgPresentMore = { fg = colors.yellow, bg = colors.bg, bold = true },
    OrgPresentBorder = { fg = colors.purple, bg = colors.bg },
    OrgPresentTitle = { fg = colors.bg, bg = colors.pink, bold = true },
    OrgPresentShadow = { fg = colors.black },
    OrgPresentMeta = { fg = colors.purple, italic = true },
    OrgPresentCode = { bg = colors.menu },
    OrgPresentLabel = { fg = colors.bg, bg = colors.purple, bold = true },
    OrgPresentQuote = { fg = colors.purple },
    OrgPresentBullet = { fg = colors.pink, bold = true },
    OrgPresentNumber = { fg = colors.pink, bold = true },
    OrgPresentCheck = { fg = colors.green, bold = true },
    OrgPresentTableHead = { fg = colors.cyan, bold = true },
    OrgPresentDone = { fg = colors.purple, bg = colors.bg },
    OrgPresentLeft = { fg = colors.selection, bg = colors.bg },
    OrgPresentCount = { fg = colors.pink, bg = colors.bg, bold = true },
    OrgPresentStep = { fg = colors.purple, bg = colors.bg },
    OrgPresentBackdrop = { bg = colors.black },
    OrgPresentOutput = { fg = colors.fg, bg = colors.menu },
    OrgPresentError = { fg = colors.red, bg = colors.menu },
  }
end

local function diagnostics(colors)
  local ret = {}
  for severity, color in pairs({
    Error = colors.red,
    Warn = colors.yellow,
    Info = colors.cyan,
    Hint = colors.cyan,
    Ok = colors.green,
  }) do
    for _, kind in ipairs({ "", "Sign", "Floating", "VirtualText", "VirtualLines" }) do
      ret["Diagnostic" .. kind .. severity] = { fg = color }
    end
    ret["DiagnosticUnderline" .. severity] = { undercurl = true, sp = color }
  end
  return ret
end

local function tools(colors)
  local function block(color)
    return { fg = colors.bg, bg = color, bold = true }
  end
  return {
    SnacksImageMath = { fg = colors.fg },
    NeotestPassed = { fg = colors.green },
    NeotestFailed = { fg = colors.red },
    NeotestRunning = { fg = colors.yellow },
    NeotestSkipped = { fg = colors.comment },
    NeotestWatching = { fg = colors.yellow },
    NeotestMarked = { fg = colors.orange, bold = true },
    NeotestTarget = { fg = colors.pink },
    NeotestNamespace = { fg = colors.purple },
    NeotestFile = { fg = colors.cyan },
    NeotestDir = { fg = colors.cyan },
    NeotestIndent = { fg = colors.comment },
    NeotestExpandMarker = { fg = colors.comment },
    NeotestAdapterName = { fg = colors.purple, bold = true },
    NeotestWinSelect = { fg = colors.cyan, bold = true },
    MasonHeader = block(colors.purple),
    MasonHeaderSecondary = block(colors.cyan),
    MasonHighlight = { fg = colors.cyan },
    MasonHighlightBlock = block(colors.cyan),
    MasonHighlightBlockBold = block(colors.cyan),
    MasonHighlightSecondary = { fg = colors.purple },
    MasonHighlightBlockSecondary = block(colors.purple),
    MasonHighlightBlockBoldSecondary = block(colors.purple),
    MasonMuted = { fg = colors.comment },
    MasonMutedBlock = { fg = colors.fg, bg = colors.selection },
    MasonMutedBlockBold = { fg = colors.fg, bg = colors.selection, bold = true },
  }
end

function M.overrides(colors)
  return vim.tbl_extend(
    "error",
    editor(colors),
    diff(colors),
    floats(colors),
    bars(colors),
    org(colors),
    slides(colors),
    diagnostics(colors),
    tools(colors)
  )
end

local function redraw_formulas()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.b[buf].snacks_image_attached then
      -- why: the group exists only where the terminal can draw a picture in the text
      pcall(vim.api.nvim_exec_autocmds, "BufWritePost", {
        group = "snacks.image.inline." .. buf,
        buffer = buf,
      })
    end
  end
end

local function clear_backgrounds()
  for _, name in ipairs(BACKGROUNDS) do
    local spec = vim.api.nvim_get_hl(0, { name = name, link = false })
    spec.bg, spec.ctermbg = nil, nil
    vim.api.nvim_set_hl(0, name, spec)
  end
end

function M.apply()
  local colors = palette.refresh()
  if require("config.settings").transparent then
    colors.transparent = true
    clear_backgrounds()
  end
  for name, spec in pairs(M.overrides(colors)) do
    vim.api.nvim_set_hl(0, name, spec)
  end
  palette.fill_terminal(colors)
  redraw_formulas()
end

function M.setup()
  local group = vim.api.nvim_create_augroup("user_theme", { clear = true })
  vim.api.nvim_create_autocmd("ColorSchemePre", {
    group = group,
    callback = palette.forget_terminal,
  })
  vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = M.apply })
end

return M
