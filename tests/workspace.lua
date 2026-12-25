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

T.case("waiting for an answer", function()
  local poll = require("dotfiles.poll")
  local asked, got = 0, {}
  local function wait()
    vim.wait(1000, function()
      return #got > 0
    end, 5)
  end
  poll.until_answer(5, 500, function()
    asked = asked + 1
    return asked == 3 and "here" or nil
  end, function(answer)
    got[#got + 1] = answer or "nothing"
  end)
  wait()
  vim.wait(30)
  T.eq("poll: it asks until answered, then no more", { asked, got }, { 3, { "here" } })
  got = {}
  poll.until_answer(5, 20, function() end, function(answer)
    got[#got + 1] = answer or "nothing"
  end)
  wait()
  T.eq("poll: out of time, it is told nothing came", got, { "nothing" })
  got = {}
  local cancel = poll.until_answer(5, 500, function()
    return "late"
  end, function(answer)
    got[#got + 1] = answer
  end)
  cancel()
  cancel()
  vim.wait(30)
  T.eq("poll: cancelled, it is never told", got, {})
end)

T.done()
