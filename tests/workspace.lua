local T = dofile(vim.env.DOT .. "/tests/lib.lua")

T.case("the float style", function()
  local float = require("dotfiles.ui.float").win("Terminal")
  T.eq("float: the same style everywhere", {
    float.position,
    float.border,
    float.title,
    float.backdrop,
  }, { "float", "rounded", " Terminal ", 60 })
end)

T.case("sessions", function()
  local wanted = require("dotfiles.session").wanted
  T.eq("session: kept for a normal start, not for a diff or a script", {
    wanted({ "nvim", "a.txt" }),
    wanted({ "nvim", "-d", "a", "b" }),
    wanted({ "nvim", "--headless", "a.txt" }),
  }, { true, false, false })
end)

T.done()
