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

function M.overrides(colors)
  return vim.tbl_extend("error", editor(colors), diff(colors), floats(colors), bars(colors))
end

return M
