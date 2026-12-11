local T = dofile(vim.env.DOT .. "/tests/lib.lua")

local toggles = require("dotfiles.toggles")
toggles.map()
local function press(lhs)
  local map = vim.fn.maparg(vim.keycode(lhs), "n", false, true)
  if not map.callback then
    T.eq(lhs .. " is mapped", false, true)
    return
  end
  map.callback()
end
local function all(option)
  local values = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    values[#values + 1] = vim.wo[win][option]
  end
  return values
end

local root = T.dir({ ["a.lua"] = { "local a = 1" }, ["b.md"] = { "# B" } })
vim.cmd("edit " .. root .. "/a.lua")
vim.cmd("vsplit " .. root .. "/b.md")
local lua_win, md_win = vim.fn.bufwinid(root .. "/a.lua"), vim.fn.bufwinid(root .. "/b.md")
local buf = vim.api.nvim_win_get_buf(lua_win)
local wrap = vim.wo[lua_win].wrap

T.case("Space u w", function()
  press("<leader>uw")
  T.eq("Space u w changes every window", all("wrap"), { not wrap, not wrap })
  press("<leader>uw")
  T.eq("Space u w again restores them", all("wrap"), { wrap, wrap })

  vim.api.nvim_set_current_win(md_win)
  vim.wo[md_win].wrap = not wrap
  toggles.apply(lua_win)
  T.eq("a window that changes wrap with vim.wo does not leak it", vim.wo[lua_win].wrap, wrap)
  press("<leader>uw")
  T.eq("Space u w from that window still reads the real value", vim.wo[lua_win].wrap, not wrap)
  press("<leader>uw")
end)

T.case("Space u w in a review", function()
  vim.cmd("tabnew " .. root .. "/a.lua")
  local review_win = vim.api.nvim_get_current_win()
  vim.t.review = true
  vim.wo[review_win].wrap = false
  local warned
  T.stub(vim, "notify", function(msg, level)
    warned = { msg, level }
  end)
  press("<leader>uw")
  T.eq("a review keeps its sides unwrapped", vim.wo[review_win].wrap, false)
  T.eq("Space u w in a review leaves the toggle alone", vim.wo[lua_win].wrap, wrap)
  T.eq(
    "Space u w in a review says why",
    warned,
    { "Wrap stays off in a review: it would misalign the two sides", vim.log.levels.WARN }
  )
  vim.cmd("tabclose")
end)

T.case("Space u C and Space u m with a review open", function()
  vim.lsp.codelens.enable(false)
  vim.cmd("tabnew")
  vim.t.review = true
  vim.cmd("tabprevious")
  local said = {}
  T.stub(vim, "notify", function(msg)
    said[#said + 1] = msg
  end)
  press("<leader>uC")
  T.eq("Space u C with a review open leaves lenses off", vim.lsp.codelens.is_enabled(), false)
  local markdown = require("render-markdown")
  local rendering = markdown.get()
  press("<leader>um")
  T.eq("Space u m with a review open changes nothing", markdown.get(), rendering)
  T.eq("and they say why", said, {
    "Code lens stays off while a review is open: it would misalign the two sides",
    "Markdown rendering stays off while a review is open: it would misalign the two sides",
  })
  vim.cmd("tabnext | tabclose")
  press("<leader>uC")
  T.eq("Space u C works again without a review", vim.lsp.codelens.is_enabled(), true)
  press("<leader>uC")
end)

T.case("Space u L and Space u c", function()
  local relative = vim.wo[lua_win].relativenumber
  press("<leader>uL")
  T.eq("Space u L changes relative numbers", all("relativenumber"), { not relative, not relative })
  press("<leader>uL")
  T.eq("conceal is on in prose only", all("conceallevel"), { 0, 2 })
  press("<leader>uc")
  T.eq("Space u c changes conceal in prose and leaves code alone", all("conceallevel"), { 0, 0 })
  press("<leader>uc")
  local json = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_win_set_buf(lua_win, json)
  vim.bo[json].filetype = "json"
  T.eq("a JSON file shows its quotes", vim.wo[lua_win].conceallevel, 0)
  vim.bo[json].filetype = "markdown"
  T.eq("and a buffer that becomes prose hides its markup", vim.wo[lua_win].conceallevel, 2)
  vim.api.nvim_win_set_buf(lua_win, buf)
  vim.api.nvim_buf_delete(json, { force = true })
end)

T.case("Space u s", function()
  T.eq(
    "spelling is on in prose only",
    { vim.wo[md_win].spell, vim.wo[lua_win].spell },
    { true, false }
  )
  press("<leader>us")
  T.eq("Space u s turns prose spelling off", vim.wo[md_win].spell, false)
  press("<leader>us")
end)

T.case("keep_local_opts", function()
  vim.api.nvim_set_current_win(lua_win)
  T.stub(vim.b[buf], "keep_local_opts", true)
  vim.wo[lua_win][0].wrap = not wrap
  press("<leader>uw")
  press("<leader>uw")
  T.eq("keep_local_opts keeps a buffer's own wrap", vim.wo[lua_win].wrap, not wrap)
end)

T.case("Space u T", function()
  press("<leader>uT")
  T.eq("Space u T stops treesitter", vim.treesitter.highlighter.active[buf] == nil, true)
  press("<leader>uT")
  T.eq("Space u T starts it again", vim.treesitter.highlighter.active[buf] ~= nil, true)
end)

T.case("Space u f and Space u F", function()
  vim.api.nvim_set_current_win(lua_win)
  press("<leader>uf")
  T.eq("Space u f turns format on save off everywhere", vim.g.disable_autoformat, true)
  press("<leader>uf")
  T.eq("Space u f again turns it back on", vim.g.disable_autoformat, false)
  press("<leader>uF")
  T.eq(
    "Space u F turns it off in this buffer only",
    { vim.b[buf].disable_autoformat, vim.g.disable_autoformat },
    { true, false }
  )
  press("<leader>uF")
  T.eq("Space u F again turns it back on", vim.b[buf].disable_autoformat, false)
end)

T.case("Space u C", function()
  local lens = vim.lsp.codelens.is_enabled()
  press("<leader>uC")
  T.eq("Space u C turns code lens off or on everywhere", vim.lsp.codelens.is_enabled(), not lens)
  press("<leader>uC")
  T.eq("Space u C again restores it", vim.lsp.codelens.is_enabled(), lens)
end)

T.case("the values come from setup", function()
  T.stub(package.loaded, "dotfiles.toggles", nil)
  local fresh = require("dotfiles.toggles")
  fresh.setup()
  local seeded = vim.go.conceallevel
  vim.api.nvim_set_current_win(lua_win)
  vim.wo[lua_win].conceallevel = seeded == 0 and 2 or 0
  fresh.apply(md_win)
  T.eq(
    "the values come from setup, not from the window current at the first apply",
    vim.wo[md_win].conceallevel,
    seeded
  )
end)

T.case("every Space u toggle has its key", function()
  require("dotfiles.toggles").map()
  local missing = vim.tbl_filter(function(key)
    return vim.fn.maparg("<leader>u" .. key, "n") == ""
  end, vim.split("s w L c h C m x f F T d g S z D M n", " "))
  T.eq("Space u has all of its toggles and the dismiss key", missing, {})
end)

T.done()
