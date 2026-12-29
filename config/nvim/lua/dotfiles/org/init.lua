local category = require("dotfiles.org.category")
local formulas = require("dotfiles.org.math")
local keys = require("dotfiles.org.keys")
local run = require("dotfiles.org.run")

local M = {}

function M.setup()
  formulas.setup()
  category.setup()
end

M.setup_run = run.setup
M.name_keys = keys.name

return M
