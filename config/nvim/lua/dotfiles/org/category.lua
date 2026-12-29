local M = {}

local HUES = 6
local ns = vim.api.nvim_create_namespace("dotfiles_org_category")

function M.group(name, prefix)
  local sum = 0
  for i = 1, #name do
    sum = (sum * 31 + name:byte(i)) % 997
  end
  return (prefix or "OrgCategory") .. (sum % HUES + 1)
end

function M.span(line)
  local from, name, to = line:match("^  ()([^%s:][^:]*)():")
  if from then
    return from - 1, to - 1, name
  end
end

function M.setup()
  vim.api.nvim_set_decoration_provider(ns, {
    on_win = function(_, _, buf)
      return vim.bo[buf].filetype == "orgagenda"
    end,
    on_line = function(_, _, buf, row)
      local from, to, name = M.span(vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or "")
      if from then
        vim.api.nvim_buf_set_extmark(buf, ns, row, from, {
          end_col = to,
          hl_group = M.group(name),
          priority = 10000,
          ephemeral = true,
        })
      end
    end,
  })
end

return M
