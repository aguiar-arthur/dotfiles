local M = {}

local function editor(colors)
  return {
    NormalNC = { bg = colors.menu },
    SnacksIndent = { fg = "#343746" },
    SnacksIndentScope = { fg = colors.purple },
    LspInlayHint = { fg = colors.comment, italic = true },
    LspReferenceText = { underline = true, sp = colors.comment },
    LspReferenceRead = { underline = true, sp = colors.comment },
    LspReferenceWrite = { underline = true, sp = colors.orange },
    RainbowDelimiterViolet = { fg = colors.purple },
    RainbowDelimiterCyan = { fg = colors.cyan },
    RainbowDelimiterGreen = { fg = colors.green },
    RainbowDelimiterOrange = { fg = colors.orange },
    RainbowDelimiterYellow = { fg = colors.yellow },
    RainbowDelimiterRed = { fg = colors.pink },
    WinBar = { fg = colors.fg, bg = colors.bg },
    WinBarNC = { fg = colors.comment, bg = colors.menu },
    DropBarIconUISeparator = { fg = colors.comment },
    DropBarKindDir = { fg = colors.comment },
    DropBarKindFile = { fg = colors.fg, bold = true },
  }
end

local function diff(colors)
  return {
    DiffAdd = { bg = "#2f4f42" },
    DiffDelete = { bg = "#4f323c", fg = "#6c4652" },
    DiffChange = { bg = "#34414e" },
    DiffText = { bg = "#466372", bold = true },
    SnacksPickerGitStatusModified = { fg = colors.cyan },
    SnacksPickerGitStatusAdded = { fg = colors.bright_green },
    SnacksPickerGitStatusDeleted = { fg = colors.bright_red },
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
    UserMessageBorder = { fg = colors.purple, bg = colors.bg },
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
    TabLineFill = { bg = colors.menu },
    UserTab = { fg = colors.comment, bg = colors.menu },
    UserTabSel = { fg = colors.bg, bg = colors.purple, bold = true },
    UserTabSelCap = { fg = colors.purple, bg = colors.menu },
    UserTabReview = { fg = colors.pink, bg = colors.menu },
    UserTabReviewSel = { fg = colors.pink, bg = colors.bg, bold = true },
    UserTabReviewSelCap = { fg = colors.bg, bg = colors.menu },
  }
end

local function org(colors)
  return {
    ["@org.headline.level1"] = { fg = colors.pink, bold = true },
    ["@org.headline.level2"] = { fg = colors.purple, bold = true },
    ["@org.headline.level3"] = { fg = colors.green, bold = true },
    ["@org.headline.level4"] = { fg = colors.yellow, bold = true },
    ["@org.headline.level5"] = { fg = colors.cyan, bold = true },
    ["@org.headline.level6"] = { fg = colors.orange, bold = true },
    ["@org.headline.level7"] = { fg = colors.pink },
    ["@org.headline.level8"] = { fg = colors.purple },
    ["@org.keyword.todo"] = { fg = colors.red, bold = true },
    ["@org.keyword.done"] = { fg = colors.green, bold = true },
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
    ["@org.code"] = { fg = colors.green },
    ["@org.verbatim"] = { fg = colors.green },
    ["@org.hyperlink"] = { fg = colors.cyan, underline = true },
    ["@org.agenda.scheduled"] = { fg = colors.green },
    ["@org.agenda.scheduled_past"] = { fg = colors.orange },
    ["@org.agenda.deadline"] = { fg = colors.red },
    ["@org.agenda.today"] = { fg = colors.pink, bold = true },
    SniprunVirtualTextOk = { fg = colors.green, bg = colors.menu },
    SniprunVirtualTextErr = { fg = colors.red, bg = colors.menu },
    SniprunFloatingWinOk = { fg = colors.green },
    SniprunFloatingWinErr = { fg = colors.red },
    OrgPresentNormal = { fg = colors.fg, bg = colors.bg },
    OrgPresentBorder = { fg = colors.purple, bg = colors.bg },
    OrgPresentTitle = { fg = colors.bg, bg = colors.pink, bold = true },
    OrgPresentShadow = { fg = colors.black },
    OrgPresentMeta = { fg = colors.purple, italic = true },
    OrgPresentCode = { bg = colors.menu },
    OrgPresentLabel = { fg = colors.bg, bg = colors.purple, bold = true },
    OrgPresentQuote = { fg = colors.purple },
    OrgPresentQuoteText = { fg = colors.fg, italic = true },
    OrgPresentBullet = { fg = colors.pink, bold = true },
    OrgPresentNumber = { fg = colors.pink, bold = true },
    OrgPresentCheck = { fg = colors.green, bold = true },
    OrgPresentUncheck = { fg = colors.comment },
    OrgPresentTableHead = { fg = colors.cyan, bold = true },
    OrgPresentTableRule = { fg = colors.comment },
    OrgPresentDone = { fg = colors.purple, bg = colors.bg },
    OrgPresentLeft = { fg = colors.selection, bg = colors.bg },
    OrgPresentCount = { fg = colors.pink, bg = colors.bg, bold = true },
    OrgPresentDeck = { fg = colors.comment, bg = colors.bg, italic = true },
    OrgPresentTime = { fg = colors.comment, bg = colors.bg },
    OrgPresentMore = { fg = colors.yellow, bg = colors.bg, bold = true },
    OrgPresentStep = { fg = colors.purple, bg = colors.bg },
    OrgPresentBackdrop = { bg = colors.black },
    OrgPresentOutput = { fg = colors.green, bg = colors.menu },
    OrgPresentError = { fg = colors.red, bg = colors.menu },
  }
end

function M.overrides(colors)
  return vim.tbl_extend(
    "error",
    editor(colors),
    diff(colors),
    floats(colors),
    bars(colors),
    org(colors)
  )
end

return M
