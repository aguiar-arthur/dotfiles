local M = {}

---One folder per project under Neovim's cache, so auxiliary files never reach the project.
---@param info { root: string }
---@return string
function M.aux_dir(info)
  local name = vim.fs.basename(info.root)
  return ("%s/latex/%s-%s"):format(
    vim.fn.stdpath("cache"),
    name,
    vim.fn.sha256(info.root):sub(1, 8)
  )
end

local build_group = vim.api.nvim_create_augroup("user_latex_build", { clear = true })

---Compiles once, opens the PDF when the build succeeds and says so when it fails.
function M.build()
  local name = vim.fn.expand("%:t:r")
  vim.api.nvim_clear_autocmds({ group = build_group })
  vim.api.nvim_create_autocmd("User", {
    group = build_group,
    pattern = "VimtexEventCompileSuccess",
    once = true,
    callback = function()
      vim.api.nvim_clear_autocmds({ group = build_group })
      vim.cmd("VimtexView")
      vim.notify(name .. ".pdf is ready", vim.log.levels.INFO)
    end,
  })
  vim.api.nvim_create_autocmd("User", {
    group = build_group,
    pattern = "VimtexEventCompileFailed",
    once = true,
    callback = function()
      vim.api.nvim_clear_autocmds({ group = build_group })
      vim.notify(name .. ".pdf failed to build: ,le lists the errors", vim.log.levels.ERROR)
    end,
  })
  vim.cmd("VimtexCompileSS")
end

return M
