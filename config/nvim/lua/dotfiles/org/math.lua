local M = {}

local done = false

local WANTED = {
  usetikzlibrary = "tikz",
  tikzset = "tikz",
  tikzstyle = "tikz",
  usepgfplotslibrary = "pgfplots",
  pgfplotsset = "pgfplots",
}

local function lines(buf)
  local ret = {}
  for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    local text = line:match("^#%+[Ll][Aa][Tt][Ee][Xx]_[Hh][Ee][Aa][Dd][Ee][Rr][%w_]*:%s*(.-)%s*$")
    if text and text ~= "" then
      ret[#ret + 1] = text
    end
  end
  return ret
end

function M.split(buf)
  local packages, rest = {}, {}
  for _, text in ipairs(lines(buf)) do
    local names = text:match("^\\usepackage%s*%[?[^%]{]-%]?%s*{(.-)}")
    if names then
      vim.list_extend(packages, vim.split(names, ",%s*", { trimempty = true }))
    else
      for command in text:gmatch("\\(%a+)") do
        if WANTED[command] then
          packages[#packages + 1] = WANTED[command]
        end
      end
      rest[#rest + 1] = text
    end
  end
  return packages, rest
end

local DIAGRAMS = {
  tikzpicture = true,
  tikzcd = true,
  circuitikz = true,
  forest = true,
  ganttchart = true,
  sequencediagram = true,
}

function M.is_diagram(tex)
  return DIAGRAMS[(tex or ""):match("^%s*\\begin{(%a+)}")] == true
end

function M.style_diagram(document)
  return (
    document:gsub("{ \\%a+ \\selectfont", function()
      return "{ \\fontfamily{phv}\\small \\selectfont"
    end, 1)
  )
end

function M.setup()
  if done then
    return
  end
  done = true
  local doc = Snacks.image.doc
  local packages, header, attach = doc.get_packages, doc.get_header, doc._attach
  -- why: org-present draws the formulas of a presentation buffer itself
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
  local latex = doc.transforms.latex
  doc.transforms.latex = function(img, ctx)
    local diagram = vim.bo[ctx.buf].filetype == "org" and M.is_diagram(img.content)
    latex(img, ctx)
    if diagram then
      img.content = M.style_diagram(img.content)
    end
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

function M.clear()
  local removed = M.clear_cache()
  vim.api.nvim_exec_autocmds("BufWritePost", { buffer = 0 })
  vim.notify(("Cleared %d formula files"):format(removed), vim.log.levels.INFO)
end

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
