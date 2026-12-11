local present = require("dotfiles.org.present")
local run = require("dotfiles.org.run")

local M = {}

M.setup_run = run.setup
M.watch_presentations = present.watch

return M
