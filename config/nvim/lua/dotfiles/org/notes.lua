local M = {}

local function folder()
  return require("dotfiles.org.folder").dir() .. "/notes"
end

function M.complete(lead)
  local root = folder()
  local names = vim.tbl_map(function(path)
    return path:sub(#root + 2, -#".org" - 1)
  end, vim.fn.globpath(root, "**/*.org", false, true))
  return vim.tbl_filter(function(name)
    return vim.startswith(name, lead or "")
  end, names)
end

-- why: a capture template keeps the first subject it asked for, so each note gets a new one
function M.capture()
  vim.ui.input({
    prompt = "Subject: ",
    completion = "customlist,v:lua.require'dotfiles.org.notes'.complete",
  }, function(subject)
    subject = (vim.trim(subject or ""):gsub("%.org$", ""):gsub("/+$", ""))
    if subject == "" then
      return
    end
    local template = require("orgmode.capture.template"):new({
      description = "Note on a subject",
      template = "* %?\n  %u",
      target = folder() .. "/" .. subject .. ".org",
    })
    require("orgmode").instance().capture:open_template(template)
  end)
end

return M
