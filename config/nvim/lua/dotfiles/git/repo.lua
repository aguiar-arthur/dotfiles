local M = {}

M.NETWORK_TIMEOUT_MS = 15000

function M.short(commit)
  return commit:sub(1, 7)
end

function M.run(...)
  local result = vim.system({ "git", ... }, { text = true }):wait()
  return result.code == 0 and vim.trim(result.stdout) or nil
end

---@return string? the commit where the branch checked out in dir left `base`
function M.fork(dir, base)
  return M.run("-C", dir, "merge-base", base, "HEAD")
end

---Runs `gh` with `args` in dir; `callback` gets the JSON it printed, or nil.
function M.gh(args, dir, callback)
  vim.system(
    vim.list_extend({ "gh" }, args),
    { text = true, cwd = dir, timeout = M.NETWORK_TIMEOUT_MS },
    vim.schedule_wrap(function(result)
      local ok, data = pcall(vim.json.decode, result.stdout or "")
      callback(result.code == 0 and ok and type(data) == "table" and data or nil)
    end)
  )
end

function M.dir()
  local file = vim.bo.buftype == "" and vim.api.nvim_buf_get_name(0) or ""
  local dir = file ~= "" and vim.fs.dirname(file) or ""
  return vim.fn.isdirectory(dir) == 1 and dir or vim.fn.getcwd()
end

function M.base(dir)
  dir = dir or M.dir()
  local base = M.run("-C", dir, "symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD")
  for _, name in ipairs({ "origin/main", "origin/master" }) do
    base = base or (M.run("-C", dir, "rev-parse", "--verify", "--quiet", name) and name)
  end
  if not base then
    vim.notify("No origin/HEAD, origin/main or origin/master", vim.log.levels.ERROR)
    return nil
  end
  return base, dir
end

return M
