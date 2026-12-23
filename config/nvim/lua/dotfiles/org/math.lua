local M = {}

local done = false

---@param buf number
---@return string[]
local function lines(buf)
  local ret = {}
  for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    local text = line:match("^#%+[Ll][Aa][Tt][Ee][Xx]_[Hh][Ee][Aa][Dd][Ee][Rr]%a*:%s*(.-)%s*$")
    if text and text ~= "" then
      ret[#ret + 1] = text
    end
  end
  return ret
end

---@param buf number
---@return string[] packages, string[] rest
function M.split(buf)
  local packages, rest = {}, {}
  for _, text in ipairs(lines(buf)) do
    local names = text:match("^\\usepackage%s*%[?[^%]{]-%]?%s*{(.-)}")
    if names then
      vim.list_extend(packages, vim.split(names, ",%s*", { trimempty = true }))
    else
      rest[#rest + 1] = text
    end
  end
  return packages, rest
end

---Makes Snacks.image skip a presentation (org-present draws its own formulas) and read `#+LATEX_HEADER:` lines of an Org buffer: packages join the
---preamble, any other line goes after `\begin{document}`.
function M.setup()
  if done then
    return
  end
  done = true
  local doc = Snacks.image.doc
  local packages, header, attach = doc.get_packages, doc.get_header, doc._attach
  doc._attach = function(buf)
    if
      vim.api.nvim_buf_is_valid(buf)
      and vim.bo[buf].filetype == "org"
      and vim.bo[buf].buftype == "nofile"
    then
      return
    end
    return attach(buf)
  end
  doc.get_packages = function(buf)
    if vim.bo[buf].filetype ~= "org" then
      return packages(buf)
    end
    return (M.split(buf))
  end
  doc.get_header = function(buf)
    local ret = header(buf)
    if vim.bo[buf].filetype ~= "org" then
      return ret
    end
    local _, rest = M.split(buf)
    return table.concat(vim.list_extend({ ret }, rest), "\n")
  end
end

---Deletes the pictures Snacks made of formulas, then draws the buffer's again.
---@param dir? string
---@return number removed
function M.clear_cache(dir)
  dir = dir or Snacks.image.config.cache
  local removed = 0
  for name, kind in vim.fs.dir(dir) do
    if kind == "file" and name:find("%.[%w.]+$") then
      vim.fs.rm(dir .. "/" .. name)
      removed = removed + 1
    end
  end
  return removed
end

return M
