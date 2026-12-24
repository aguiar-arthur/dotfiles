local P = {}

function P.terminal_has(text)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local lines = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), " ")
    if vim.bo[buf].buftype == "terminal" and lines:find(text, 1, true) then
      return 1
    end
  end
  return 0
end

function P.close_hovers()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "dap-view-hover" then
      vim.api.nvim_win_close(win, true)
    end
  end
end

function P.test_count(status)
  local neotest = require("neotest")
  for _, id in ipairs(neotest.state.adapter_ids()) do
    local counts = neotest.state.status_counts(id, { buffer = vim.api.nvim_get_current_buf() })
    if counts and counts[status] > 0 then
      return counts[status]
    end
  end
  return 0
end

_G.P = P
