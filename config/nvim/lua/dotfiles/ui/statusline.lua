local M = {}

local PILL = require("dotfiles.ui.icons").PILL

local MODES = { "Normal", "Insert", "Visual", "Replace", "Command", "Other" }

function M.servers(buf)
  local names = vim.tbl_map(function(client)
    return client.name
  end, vim.lsp.get_clients({ bufnr = buf or 0 }))
  return #names > 0 and ("󰒋 " .. table.concat(names, " ")) or ""
end

function M.recording()
  local register = vim.fn.reg_recording()
  return register ~= "" and ("󰑋 @" .. register) or ""
end

function M.diff()
  local summary = require("mini.statusline").section_diff({ trunc_width = 75 })
  return summary:match("%-$") and "" or summary
end

function M.fileinfo()
  local filetype = vim.bo.filetype
  local ok, icons = pcall(require, "mini.icons")
  local name = filetype ~= "" and ok and (icons.get("filetype", filetype) .. " " .. filetype)
    or filetype
  local odd = {}
  local encoding = vim.bo.fileencoding ~= "" and vim.bo.fileencoding or vim.o.encoding
  if vim.bo.buftype == "" and encoding ~= "utf-8" then
    odd[#odd + 1] = encoding
  end
  if vim.bo.buftype == "" and vim.bo.fileformat ~= "unix" then
    odd[#odd + 1] = vim.bo.fileformat
  end
  return vim.trim(name .. " " .. table.concat(odd, " "))
end

M.LOCATION = "%l:%v %p%%"

local function cap(hl, glyph)
  return ("%%#%sCap#%s"):format(hl, glyph)
end

function M.highlights()
  local line = vim.api.nvim_get_hl(0, { name = "StatusLine", link = false })
  for _, mode in ipairs(MODES) do
    local name = "MiniStatuslineMode" .. mode
    local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
    vim.api.nvim_set_hl(0, name .. "Cap", { fg = hl.bg, bg = line.bg })
  end
  local warn = vim.api.nvim_get_hl(0, { name = "DiagnosticWarn", link = false })
  vim.api.nvim_set_hl(0, "UserStatuslineRecording", { fg = warn.fg, bg = line.bg, bold = true })
end

function M.active()
  local statusline = require("mini.statusline")
  local mode, mode_hl = statusline.section_mode({ trunc_width = 120 })
  mode = mode:upper()
  return statusline.combine_groups({
    cap(mode_hl, PILL.left),
    { hl = mode_hl, strings = { mode } },
    cap(mode_hl, PILL.right),
    {
      hl = "MiniStatuslineDevinfo",
      strings = {
        statusline.section_git({ trunc_width = 40 }),
        M.diff(),
        statusline.section_diagnostics({ trunc_width = 75 }),
      },
    },
    { hl = "UserStatuslineRecording", strings = { M.recording() } },
    "%#MiniStatuslineDevinfo#",
    "%<",
    "%=",
    {
      hl = "MiniStatuslineFileinfo",
      strings = {
        vim.trim(vim.ui.progress_status()),
        M.servers(0),
        M.fileinfo(),
      },
    },
    cap(mode_hl, PILL.left),
    {
      hl = mode_hl,
      strings = {
        statusline.section_searchcount({ trunc_width = 75 }),
        M.LOCATION,
      },
    },
    cap(mode_hl, PILL.right),
  })
end

function M.hide_on_dashboard()
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("user_statusline_dashboard", { clear = true }),
    pattern = "snacks_dashboard",
    callback = function(ev)
      vim.b[ev.buf].ministatusline_disable = true
    end,
  })
end

function M.setup()
  M.highlights()
  local group = vim.api.nvim_create_augroup("user_statusline", { clear = true })
  vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = M.highlights })
  -- why: starting or ending a macro changes no mode, so nothing else redraws the statusline
  vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave" }, {
    group = group,
    callback = function()
      vim.schedule(vim.cmd.redrawstatus)
    end,
  })
end

return M
