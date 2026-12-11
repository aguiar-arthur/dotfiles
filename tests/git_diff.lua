local T = dofile(vim.env.DOT .. "/tests/lib.lua")
local G = loadfile(vim.env.DOT .. "/tests/git_lib.lua")(T)

local review = G.review
local root = G.root
local event = G.event
local new_review = G.new_review
local reset = G.reset
local capture = G.capture

T.case("git: nothing misaligns the two sides of a review", function()
  local first = reset()
  event("CodeDiffClose", first)
  local markdown, context = require("render-markdown"), require("treesitter-context")
  vim.lsp.codelens.enable(true)
  vim.diagnostic.config({ virtual_lines = { current_line = true } })
  markdown.enable()
  context.enable()
  local function state()
    return {
      vim.lsp.codelens.is_enabled(),
      vim.diagnostic.config().virtual_lines,
      markdown.get(),
      context.enabled(),
    }
  end
  local before = state()
  local review_tab = new_review()
  T.eq("git: lenses, virtual lines, Markdown and context go off", state(), {
    false,
    false,
    false,
    false,
  })
  event("CodeDiffClose", review_tab)
  T.eq("git: the last review to close brings them back", state(), before)
  vim.lsp.codelens.enable(false)
  local off = new_review()
  event("CodeDiffClose", off)
  T.eq("git: what was off stays off", vim.lsp.codelens.is_enabled(), false)
  local loaded
  T.stub(require("lazy"), "load", function(opts)
    loaded = opts.plugins
  end)
  event("CodeDiffClose", new_review())
  T.eq(
    "git: a review loads the servers first, so their setup cannot turn lenses back on",
    loaded,
    { "nvim-lspconfig" }
  )
  vim.lsp.codelens.enable(true)
  vim.cmd("silent! tabonly")
end)

T.case("git: a native diff stays aligned too", function()
  local first = reset()
  event("CodeDiffClose", first)
  require("dotfiles.git").watch_diff()
  vim.lsp.codelens.enable(true)
  vim.cmd("edit " .. root .. "/src/a.py")
  local function open_diff()
    vim.cmd("diffthis")
    vim.cmd("vnew")
    vim.bo.buftype = "nofile"
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "proposal" })
    vim.cmd("diffthis")
  end
  local function lens_becomes(state)
    vim.wait(300, function()
      return vim.lsp.codelens.is_enabled() == state
    end)
    return vim.lsp.codelens.is_enabled()
  end
  open_diff()
  T.eq("git: lenses go off with a diff, as Claude's proposals are", lens_becomes(false), false)
  vim.cmd("diffoff!")
  T.eq("git: and come back without one", lens_becomes(true), true)
  vim.cmd("only")
  open_diff()
  lens_becomes(false)
  vim.cmd("only")
  T.eq("git: closing its windows brings them back as well", lens_becomes(true), true)
  vim.cmd("diffoff!")
end)

T.case("git: a review has no path bar", function()
  reset()
  local windows = require("dotfiles.windows")
  vim.cmd("edit " .. root .. "/src/a.py")
  windows.enter(vim.api.nvim_get_current_win())
  T.eq("git: a file window outside a review has it", vim.wo.winbar, windows.file_bar())
  vim.cmd("$tabnew " .. root .. "/src/b.py")
  local side = vim.api.nvim_get_current_win()
  windows.enter(side)
  T.eq("git: a window that becomes a side has it at first", vim.wo[side].winbar, windows.file_bar())
  event("CodeDiffOpen", vim.api.nvim_get_current_tabpage())
  T.eq("git: CodeDiffOpen takes it away, it would push that side down", vim.wo[side].winbar, "")
  windows.enter(side)
  T.eq("git: and entering the side does not bring it back", vim.wo[side].winbar, "")
  T.eq("git: the side still gets the cursor line", vim.wo[side].cursorline, true)
  vim.cmd("silent! tabonly")
end)

T.case("git: ignoring whitespace in reviews", function()
  local function ignoring()
    return require("codediff.config").options.diff.ignore_trim_whitespace
  end
  capture(function()
    require("dotfiles.git.view").toggle_whitespace()
  end)
  T.eq("git: the key turns it on and says so", { ignoring(), G.warned ~= nil }, {
    true,
    true,
  })
  require("dotfiles.git.view").toggle_whitespace()
  T.eq("git: and off again", ignoring(), false)
end)

T.done()
