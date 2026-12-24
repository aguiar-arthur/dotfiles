local M = {}

function M.close_terminal(buf)
  local term
  for _, t in ipairs(Snacks.terminal.list()) do
    term = t.buf == buf and t or term
  end
  -- why: Snacks reports the shell killed here as a terminal that failed
  for _, au in
    ipairs(term and vim.api.nvim_get_autocmds({ group = term.augroup, event = "TermClose" }) or {})
  do
    vim.api.nvim_del_autocmd(au.id)
  end
  vim.api.nvim_buf_delete(buf, { force = true })
end

function M.close_buffer()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].filetype == "snacks_dashboard" then
    return
  elseif vim.bo[buf].buftype == "terminal" then
    M.close_terminal(buf)
  else
    Snacks.bufdelete()
  end
end

function M.close_buffers(which)
  Snacks.bufdelete[which]()
end

return M
