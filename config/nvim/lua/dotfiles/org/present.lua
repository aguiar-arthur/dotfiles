local M = {}

local smeared

-- why: smear-cursor draws a cursor of its own, over slides that hide the real one
function M.hold_smear(presenting)
  local smear = package.loaded.smear_cursor
  if not smear then
    return
  end
  if presenting then
    smeared = smear.enabled
    smear.enabled = false
  elseif smeared then
    smear.enabled = true
  end
end

function M.watch()
  vim.api.nvim_create_autocmd("User", {
    group = vim.api.nvim_create_augroup("user_present_smear", { clear = true }),
    pattern = { "OrgPresentEnter", "OrgPresentLeave" },
    callback = function(ev)
      M.hold_smear(ev.match == "OrgPresentEnter")
    end,
  })
end

return M
