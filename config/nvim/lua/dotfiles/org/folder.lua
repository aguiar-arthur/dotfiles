local M = {}

function M.dir()
  return vim.fn.expand(require("config.settings").org.dir)
end

function M.calendar()
  return M.dir() .. "/calendar.org"
end

function M.agenda()
  return vim.tbl_map(function(glob)
    return M.dir() .. "/" .. glob
  end, require("config.settings").org.agenda)
end

function M.pick(source, opts)
  local path = M.dir()
  if vim.fn.isdirectory(path) == 0 then
    vim.notify("No Org folder yet: " .. path .. " (Space n c creates it)", vim.log.levels.WARN)
    return
  end
  Snacks.picker[source](vim.tbl_extend("force", opts, { cwd = path }))
end

return M
