local M = {}

function M.id()
  local file = require("orgmode").files:get_current_file()
  local headline = file:get_closest_headline_or_nil()
  local id = headline and headline:get_property("ID", true) or file:get_property("ID")
  return id and vim.trim(id)
end

function M.backlinks()
  local id = M.id()
  if not id then
    vim.notify("No ID here, so no link points to it (,ls gives it one)", vim.log.levels.INFO)
    return
  end
  require("dotfiles.org.folder").pick("grep", {
    title = "Backlinks",
    search = "id:" .. id,
    regex = false,
    live = false,
    glob = "*.org",
  })
end

return M
