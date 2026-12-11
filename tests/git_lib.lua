local T = ...
local G = {}

local buffers = require("dotfiles.buffers")
local compare = require("dotfiles.git.compare")
local jump = require("dotfiles.git.jump")
local log_actions = require("dotfiles.git.log")
local pr = require("dotfiles.git.pr")
local review = require("dotfiles.git.review")
local reviewed = require("dotfiles.git.reviewed")
local tabline = require("dotfiles.tabline")
require("dotfiles.git").setup()

local root = T.dir({
  ["src/a.py"] = {},
  ["src/b.py"] = {},
  ["src/c.py"] = {},
  ["src/d.py"] = {},
})

local function event(pattern, tab)
  vim.api.nvim_exec_autocmds("User", { pattern = pattern, data = { tabpage = tab } })
end

local function new_review()
  vim.cmd("$tabnew")
  local tab = vim.api.nvim_get_current_tabpage()
  event("CodeDiffOpen", tab)
  return tab
end

local function settle()
  vim.wait(10, function()
    return false
  end)
end

local function reset()
  settle()
  review.close_all()
  settle()
  vim.cmd("silent! tabonly")
  vim.cmd("silent! only")
  vim.cmd("enew")
  vim.t.review = nil
  return vim.api.nvim_get_current_tabpage()
end

-- Runs fn with notifications caught: the last one is in G.warned.
local function capture(fn)
  G.warned = nil
  T.stub(vim, "notify", function(msg)
    G.warned = msg
  end)
  fn()
end

local session = require("dotfiles.git.session")

local function git_repo(dir)
  vim.fn.system({ "git", "init", "-q", "-b", "main", dir })
  return function(...)
    local command = { "git", "-C", dir, "-c", "user.name=t", "-c", "user.email=t@t", ... }
    return vim.trim(vim.system(command, { text = true }):wait().stdout)
  end
end

local function write(dir, files)
  for path, line in pairs(files) do
    vim.fn.mkdir(vim.fs.dirname(dir .. "/" .. path), "p")
    vim.fn.writefile({ line }, dir .. "/" .. path)
  end
end

local function real_review(dir, ...)
  local cwd = vim.fn.getcwd()
  local before = vim.api.nvim_get_current_tabpage()
  vim.cmd.cd(dir)
  vim.cmd({ cmd = "CodeDiff", args = { ... } })
  vim.wait(5000, function()
    local tab = vim.api.nvim_get_current_tabpage()
    return tab ~= before and session.current(tab) ~= nil
  end)
  vim.cmd.cd(cwd)
  return vim.api.nvim_get_current_tabpage()
end

local function collapse_folders(tab)
  local tree = require("codediff.ui.lifecycle").get_panel(tab).view.tree
  local function walk(ids)
    for _, id in ipairs(ids) do
      local node = tree:get_node(id)
      walk(node:get_child_ids() or {})
      if node.data and node.data.type == "directory" then
        node:collapse()
      end
    end
  end
  walk(vim.tbl_map(function(node)
    return node:get_id()
  end, tree:get_nodes()))
  tree:render()
end

G.buffers = buffers
G.compare = compare
G.jump = jump
G.log_actions = log_actions
G.pr = pr
G.review = review
G.reviewed = reviewed
G.tabline = tabline
G.root = root
G.event = event
G.new_review = new_review
G.settle = settle
G.reset = reset
G.capture = capture
G.session = session
G.git_repo = git_repo
G.write = write
G.real_review = real_review
G.collapse_folders = collapse_folders

return G
