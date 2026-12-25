local M = {}

local function linear(channel)
  channel = channel / 255
  return channel <= 0.04045 and channel / 12.92 or ((channel + 0.055) / 1.055) ^ 2.4
end

local function gamma(channel)
  channel = channel <= 0.0031308 and channel * 12.92 or 1.055 * channel ^ (1 / 2.4) - 0.055
  return math.floor(channel * 255 + 0.5)
end

local function rgb(color)
  local r, g, b = color:match("^#(%x%x)(%x%x)(%x%x)$")
  return linear(tonumber(r, 16)), linear(tonumber(g, 16)), linear(tonumber(b, 16))
end

function M.from_hex(color)
  local r, g, b = rgb(color)
  local l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ^ (1 / 3)
  local m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ^ (1 / 3)
  local s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ^ (1 / 3)
  local x = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
  local y = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
  return {
    l = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    c = math.sqrt(x * x + y * y),
    h = math.deg(math.atan2(y, x)) % 360,
  }
end

local function to_linear(color)
  local x = color.c * math.cos(math.rad(color.h))
  local y = color.c * math.sin(math.rad(color.h))
  local l = (color.l + 0.3963377774 * x + 0.2158037573 * y) ^ 3
  local m = (color.l - 0.1055613458 * x - 0.0638541728 * y) ^ 3
  local s = (color.l - 0.0894841775 * x - 1.2914855480 * y) ^ 3
  return {
    4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
    -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
  }
end

local function displayable(channels)
  return vim.iter(channels):all(function(channel)
    return channel >= -0.0005 and channel <= 1.0005
  end)
end

function M.to_hex(color)
  local l = math.min(math.max(color.l, 0), 1)
  local c = color.c
  local channels = to_linear({ l = l, c = c, h = color.h })
  while not displayable(channels) and c > 0 do
    c = math.max(c - 0.005, 0)
    channels = to_linear({ l = l, c = c, h = color.h })
  end
  return ("#%02x%02x%02x"):format(unpack(vim.tbl_map(function(channel)
    return gamma(math.min(math.max(channel, 0), 1))
  end, channels)))
end

local function luminance(color)
  local r, g, b = rgb(color)
  return 0.2126 * r + 0.7152 * g + 0.0722 * b
end

function M.contrast(a, b)
  local x, y = luminance(a), luminance(b)
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end

return M
