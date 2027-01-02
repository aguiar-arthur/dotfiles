local M = {}

function M.options()
  local level = vim.go.conceallevel
  return {
    file_types = { "markdown" },
    latex = { enabled = false },
    win_options = { conceallevel = { default = level, rendered = level } },
  }
end

-- why: the plugin keeps wiped buffers in its list, and fails on them after a new setup
local function forget_wiped()
  local buffers = require("render-markdown.core.manager").buffers
  for i = #buffers, 1, -1 do
    if not vim.api.nvim_buf_is_valid(buffers[i]) then
      table.remove(buffers, i)
    end
  end
end

function M.setup()
  local render = require("render-markdown")
  render.setup(M.options())
  vim.api.nvim_create_autocmd("OptionSet", {
    group = vim.api.nvim_create_augroup("user_render_markdown_conceal", { clear = true }),
    pattern = "conceallevel",
    callback = function()
      if vim.v.option_type == "global" then
        local rendering = render.get()
        forget_wiped()
        render.setup(M.options())
        render.set(rendering)
      end
    end,
  })
end

return M
