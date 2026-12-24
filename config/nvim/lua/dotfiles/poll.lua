local M = {}

function M.until_answer(every, limit, check, done)
  local timer, waited = assert(vim.uv.new_timer()), 0
  local function cancel()
    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end
  end
  timer:start(
    every,
    every,
    vim.schedule_wrap(function()
      if timer:is_closing() then
        return
      end
      waited = waited + every
      local answer = check()
      if answer == nil and waited < limit then
        return
      end
      cancel()
      done(answer)
    end)
  )
  return cancel
end

return M
