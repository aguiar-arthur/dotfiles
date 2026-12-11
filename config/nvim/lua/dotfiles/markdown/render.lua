local M = {}

function M.options()
  local level = vim.go.conceallevel
  return {
    file_types = { "markdown" },
    latex = { enabled = false },
    win_options = { conceallevel = { default = level, rendered = level } },
  }
end

---Renders Markdown, again whenever the global conceal level is toggled.
function M.setup()
  local render = require("render-markdown")
  render.setup(M.options())
  vim.api.nvim_create_autocmd("OptionSet", {
    group = vim.api.nvim_create_augroup("user_render_markdown_conceal", { clear = true }),
    pattern = "conceallevel",
    callback = function()
      if vim.v.option_type == "global" then
        render.setup(M.options())
        render.set(render.get())
      end
    end,
  })
end

return M
