local M = {}

M.PILL = { left = "\u{E0B6}", right = "\u{E0B4}" }

M.SEVERITY = {
  [vim.diagnostic.severity.ERROR] = "✘",
  [vim.diagnostic.severity.WARN] = "▲",
  [vim.diagnostic.severity.INFO] = "●",
  [vim.diagnostic.severity.HINT] = "⚑",
}

M.AGENDA = {
  today = "\u{F073}",
  upcoming = "\u{F271}",
  next = "\u{F04B}",
  waiting = "\u{F017}",
  unplanned = "\u{F01C}",
  inbox = "\u{F0E0}",
}

M.DEBUG = {
  DapBreakpoint = { text = "●", texthl = "DiagnosticError" },
  DapBreakpointCondition = { text = "◆", texthl = "DiagnosticWarn" },
  DapLogPoint = { text = "◆", texthl = "DiagnosticInfo" },
  DapBreakpointRejected = { text = "○", texthl = "DiagnosticHint" },
  DapStopped = { text = "→", texthl = "DiagnosticWarn", linehl = "DiffAdd" },
}

function M.diagnostic(diagnostic)
  return M.SEVERITY[diagnostic.severity] or "●"
end

local function lsp(kind)
  local ok, icons = pcall(require, "mini.icons")
  if not ok or not kind then
    return nil
  end
  return icons.get("lsp", kind)
end

function M.kind(ctx)
  return (lsp(ctx.kind) or ctx.kind_icon) .. ctx.icon_gap
end

function M.kind_hl(ctx)
  local _, hl = lsp(ctx.kind)
  return hl or ctx.kind_hl
end

function M.kind_icon_hl(ctx)
  -- why: below the cursorline's priority (10000) the selected item would lose its icon color
  return { { group = M.kind_hl(ctx), priority = 20000 } }
end

return M
