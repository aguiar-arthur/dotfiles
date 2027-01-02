local M = {}

local css = [[
:root { color-scheme: {scheme}; }
body { max-width: 46em; margin: 2em auto; padding: 0 1em; font: 18px/1.6 -apple-system, "Helvetica Neue", sans-serif; background: {bg}; color: {fg}; }
a { color: {cyan}; } code, pre { background: {menu}; }
pre { padding: .8em; overflow-x: auto; } code { padding: .1em .3em; } img { max-width: 100%; }
table { border-collapse: collapse; } td, th { border: 1px solid {selection}; padding: .3em .7em; }
blockquote { border-left: 4px solid {purple}; margin-left: 0; padding-left: 1em; }
]]

function M.css()
  local colors = require("dotfiles.ui.palette").get()
  local values = vim.tbl_extend("error", { scheme = colors.dark and "dark" or "light" }, colors)
  return (css:gsub("{(%l+)}", values))
end

function M.build(buf, open)
  if vim.fn.executable("pandoc") == 0 then
    vim.notify("pandoc not found: brew install pandoc", vim.log.levels.ERROR)
    return
  end
  local src = vim.api.nvim_buf_get_name(buf)
  if src == "" then
    vim.notify("Save the file first", vim.log.levels.WARN)
    return
  end
  vim.api.nvim_buf_call(buf, function()
    vim.cmd("silent update")
  end)

  local dir = vim.fn.stdpath("cache") .. "/md-preview"
  vim.fn.mkdir(dir, "p")
  local cssfile = dir .. "/style.css"
  vim.fn.writefile(vim.split(M.css(), "\n"), cssfile)
  local name = vim.fn.fnamemodify(src, ":t:r")
  local out = dir .. "/" .. name .. "-" .. vim.fn.sha256(src):sub(1, 8) .. ".html"

  vim.system(
    {
      "pandoc",
      "-f",
      "markdown+tex_math_single_backslash",
      "-t",
      "html5",
      "-s",
      "--math-method=mathml",
      "--embed-resources",
      "--resource-path=" .. vim.fn.fnamemodify(src, ":p:h"),
      "--metadata",
      "pagetitle=" .. name,
      "-c",
      cssfile,
      "-o",
      out,
      src,
    },
    { text = true },
    vim.schedule_wrap(function(res)
      if res.code ~= 0 then
        vim.notify("pandoc failed:\n" .. (res.stderr or ""), vim.log.levels.ERROR)
      elseif open then
        vim.ui.open(out)
      end
    end)
  )
end

function M.attach(buf)
  buf = buf == 0 and vim.api.nvim_get_current_buf() or buf
  vim.keymap.set("n", "<localleader>p", function()
    vim.b[buf].md_preview_on = true
    M.build(buf, true)
  end, { buffer = buf, silent = true, desc = "Markdown preview (browser)" })

  vim.api.nvim_create_autocmd("BufWritePost", {
    buffer = buf,
    group = vim.api.nvim_create_augroup("user_md_preview_" .. buf, { clear = true }),
    callback = function()
      if vim.b[buf].md_preview_on then
        M.build(buf, false)
      end
    end,
  })
end

return M
