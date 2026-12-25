local oklch = require("dotfiles.ui.oklch")

local M = {}

M.TEXT_CONTRAST = 4.5
M.MUTED_CONTRAST = 2.9

local GRAY = 0.035

local ROLES = {
  red = {
    hue = 25,
    from = 5,
    to = 42,
    ansi = 1,
    groups = { "Removed", "ErrorMsg", "DiagnosticError" },
  },
  orange = {
    hue = 65,
    from = 42,
    to = 80,
    groups = { "Number", "Constant", "Operator", "Type", "DiagnosticWarn" },
  },
  yellow = {
    hue = 100,
    from = 70,
    to = 116,
    ansi = 3,
    groups = { "Type", "WarningMsg", "DiagnosticWarn" },
  },
  green = { hue = 148, from = 108, to = 170, ansi = 2, groups = { "Added", "String" } },
  cyan = {
    hue = 205,
    from = 170,
    to = 238,
    ansi = 6,
    groups = { "Special", "Operator", "DiagnosticInfo" },
  },
  purple = { hue = 295, from = 238, to = 322, ansi = 4, groups = { "Keyword", "Function" } },
  pink = { hue = 345, from = 318, to = 365, ansi = 5, groups = { "Statement", "Constant" } },
}

local current

local function group(name, attribute)
  local color = vim.api.nvim_get_hl(0, { name = name, link = false })[attribute]
  return color and ("#%06x"):format(color)
end

local function ansi(slot)
  local color = slot and vim.g["terminal_color_" .. slot]
  return type(color) == "string" and color:match("^#%x%x%x%x%x%x$") and color:lower() or nil
end

local function shade(color, amount)
  local value = oklch.from_hex(color)
  value.l = value.l * (1 - amount)
  value.c = value.c * (1 - amount)
  return oklch.to_hex(value)
end

local function shift(color, amount)
  local value = oklch.from_hex(color)
  value.l = value.l + amount
  return oklch.to_hex(value)
end

local function legible(color, backgrounds, dark, contrast)
  local value = oklch.from_hex(color)
  local function readable()
    return vim.iter(backgrounds):all(function(background)
      return oklch.contrast(color, background) >= contrast
    end)
  end
  while not readable() and value.l > 0 and value.l < 1 do
    value.l = math.min(math.max(value.l + (dark and 0.01 or -0.01), 0), 1)
    color = oklch.to_hex(value)
  end
  return color
end

local function raised(colors, away)
  local amount, color = 0.12, nil
  repeat
    color = shift(colors.bg, away * amount)
    amount = amount - 0.01
  until amount <= 0 or oklch.contrast(colors.fg, color) >= M.TEXT_CONTRAST
  return color
end

local function matches(color, role)
  local value = oklch.from_hex(color)
  local hue = value.h < role.to - 360 and value.h + 360 or value.h
  return value.c > GRAY and hue >= role.from and hue < role.to
end

local function accent(role, dark)
  local candidates = { ansi(role.ansi) }
  for _, name in ipairs(role.groups) do
    candidates[#candidates + 1] = group(name, "fg")
  end
  for _, color in ipairs(candidates) do
    if matches(color, role) then
      return color
    end
  end
  return oklch.to_hex({ l = dark and 0.78 or 0.5, c = 0.13, h = role.hue })
end

function M.read()
  local painted = group("Normal", "bg")
  local bg = painted
    or oklch.to_hex({ l = vim.o.background == "dark" and 0.28 or 0.94, c = 0, h = 0 })
  local dark = oklch.from_hex(bg).l < 0.6
  local fg = group("Normal", "fg") or oklch.to_hex({ l = dark and 0.93 or 0.2, c = 0, h = 0 })
  local away = dark and 1 or -1
  local colors = { dark = dark, bg = bg, transparent = painted == nil }

  -- why: a black background has nothing darker to put an inactive window on
  if dark and oklch.from_hex(bg).l < 0.12 then
    colors.menu = shift(bg, 0.12)
  else
    colors.menu = shade(bg, dark and 0.12 or 0.04)
  end
  colors.black = shade(bg, dark and 0.25 or 0.15)
  colors.guide = shift(bg, away * 0.05)

  local backgrounds = { bg, colors.menu }
  colors.fg = legible(fg, backgrounds, dark, M.TEXT_CONTRAST)
  local visual = group("Visual", "bg")
  local usable = visual
    and math.abs(oklch.from_hex(visual).l - oklch.from_hex(bg).l) > 0.06
    and oklch.contrast(colors.fg, visual) >= M.TEXT_CONTRAST
  colors.selection = usable and visual or raised(colors, away)
  colors.comment = legible(group("Comment", "fg") or fg, backgrounds, dark, M.MUTED_CONTRAST)
  for name, role in pairs(ROLES) do
    colors[name] = legible(accent(role, dark), backgrounds, dark, M.TEXT_CONTRAST)
  end
  return colors
end

function M.refresh()
  current = M.read()
  return current
end

function M.get()
  return current or M.refresh()
end

function M.tint(colors, color, strength)
  local bg, hue = oklch.from_hex(colors.bg), oklch.from_hex(color).h
  local away = colors.dark and 1 or -1
  local tint
  repeat
    tint = oklch.to_hex({ l = bg.l + away * 0.1 * strength, c = 0.065 * strength, h = hue })
    strength = strength - 0.05
  until strength <= 0 or oklch.contrast(colors.fg, tint) >= M.TEXT_CONTRAST
  return tint
end

function M.forget_terminal()
  for slot = 0, 15 do
    vim.g["terminal_color_" .. slot] = nil
  end
end

function M.fill_terminal(colors)
  local names = { "red", "green", "yellow", "purple", "pink", "cyan" }
  local slots = { [0] = colors.black, [7] = colors.fg, [8] = colors.comment, [15] = colors.fg }
  for slot, name in ipairs(names) do
    slots[slot], slots[slot + 8] = colors[name], colors[name]
  end
  for slot, color in pairs(slots) do
    vim.g["terminal_color_" .. slot] = vim.g["terminal_color_" .. slot] or color
  end
end

return M
