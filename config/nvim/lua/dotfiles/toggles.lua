local M = {}

M.prose = { "tex", "markdown", "org", "text", "gitcommit", "plaintex" }

M.generation = 0

M.values = {}

local function set_local(win, name, value)
  vim.api.nvim_set_option_value(name, value, { scope = "local", win = win })
end

local function managed(buf)
  return vim.bo[buf].buftype == "" and not vim.b[buf].keep_local_opts
end

local function set_prose(win, buf)
  local prose = vim.tbl_contains(M.prose, vim.bo[buf].filetype)
  set_local(win, "spell", vim.g.prose_spell ~= false and prose)
  set_local(win, "conceallevel", prose and M.values.conceallevel or 0)
end

function M.apply(win)
  local buf = vim.api.nvim_win_get_buf(win)
  if not managed(buf) then
    return
  end
  vim.b[buf].toggles_generation = M.generation
  local review = require("dotfiles.tabs").review(vim.api.nvim_win_get_tabpage(win))
  if not vim.wo[win].diff and not review then
    set_local(win, "wrap", M.values.wrap)
  end
  if not review then
    set_local(win, "relativenumber", M.values.relativenumber)
  end
  set_prose(win, buf)
end

local function apply_all()
  M.generation = M.generation + 1
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    M.apply(win)
  end
end

local function global(name, get, set, blocked)
  local notify
  if blocked then
    notify = function(state)
      local reason = blocked()
      if reason then
        vim.notify(reason, vim.log.levels.WARN, { title = name })
        return
      end
      Snacks.notify(
        (state and "Enabled" or "Disabled") .. " **" .. name .. "**",
        { title = name, level = state and vim.log.levels.INFO or vim.log.levels.WARN }
      )
    end
  end
  return Snacks.toggle({
    name = name,
    notify = notify,
    get = get,
    set = function(state)
      if blocked and blocked() then
        return
      end
      set(state)
    end,
  })
end

function M.option(name, option, on, off, blocked)
  return global(name, function()
    return M.values[option] == on
  end, function(state)
    M.values[option] = state and on or off
    vim.go[option] = M.values[option]
    apply_all()
  end, blocked)
end

local function review_blocks_wrap()
  if require("dotfiles.tabs").review() then
    return "Wrap stays off in a review: it would misalign the two sides"
  end
end

local function review_blocks(what)
  return function()
    if require("dotfiles.tabs").any_review() then
      return what .. " stays off while a review is open: it would misalign the two sides"
    end
  end
end

function M.map()
  global("Spelling (prose, all windows)", function()
    return vim.g.prose_spell ~= false
  end, function(state)
    vim.g.prose_spell = state
    apply_all()
  end):map("<leader>us")
  M.option("Wrap (all windows)", "wrap", true, false, review_blocks_wrap):map("<leader>uw")
  M.option("Relative number (all windows)", "relativenumber", true, false):map("<leader>uL")
  M.option("Conceal (prose windows)", "conceallevel", 2, 0):map("<leader>uc")
  global("Inlay hints (all buffers)", function()
    return vim.lsp.inlay_hint.is_enabled()
  end, function(state)
    vim.lsp.inlay_hint.enable(state)
  end):map("<leader>uh")
  global("Code lens (all buffers)", function()
    return vim.lsp.codelens.is_enabled()
  end, function(state)
    vim.lsp.codelens.enable(state)
  end, review_blocks("Code lens")):map("<leader>uC")
  global("Markdown rendering", function()
    return require("render-markdown").get()
  end, function(state)
    require("render-markdown")[state and "enable" or "disable"]()
  end, review_blocks("Markdown rendering")):map("<leader>um")
  global("Code context", function()
    return require("treesitter-context").enabled()
  end, function(state)
    require("treesitter-context")[state and "enable" or "disable"]()
  end):map("<leader>ux")
  global("Format on save (global)", function()
    return not vim.g.disable_autoformat
  end, function(state)
    vim.g.disable_autoformat = not state
  end):map("<leader>uf")
  global("Format on save (this buffer)", function()
    return not vim.b.disable_autoformat
  end, function(state)
    vim.b.disable_autoformat = not state
  end):map("<leader>uF")
  local treesitter = require("dotfiles.treesitter")
  global("Treesitter highlight (all buffers)", treesitter.enabled, treesitter.set):map("<leader>uT")
  Snacks.toggle.diagnostics():map("<leader>ud")
  Snacks.toggle.indent():map("<leader>ug")
  Snacks.toggle.scroll():map("<leader>uS")
  Snacks.toggle.zen():map("<leader>uz")
  Snacks.toggle.dim():map("<leader>uD")
  Snacks.toggle({
    name = "Cursor trail",
    get = function()
      return package.loaded["smear_cursor"] ~= nil and require("smear_cursor").enabled
    end,
    set = function(state)
      require("smear_cursor").enabled = state
    end,
  }):map("<leader>uM")
  vim.keymap.set("n", "<leader>un", function()
    Snacks.notifier.hide()
  end, { desc = "Dismiss notifications" })
end

-- why: Snacks.toggle needs which-key to be there to label its keys
function M.map_when_loaded()
  vim.api.nvim_create_autocmd("User", {
    group = vim.api.nvim_create_augroup("user_toggle_keys", { clear = true }),
    pattern = "VeryLazy",
    callback = M.map,
  })
end

function M.setup()
  M.values = {
    wrap = vim.go.wrap,
    relativenumber = vim.go.relativenumber,
    conceallevel = vim.go.conceallevel,
  }
  local group = vim.api.nvim_create_augroup("user_global_toggles", { clear = true })
  vim.api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    callback = function(ev)
      if vim.b[ev.buf].toggles_generation == M.generation then
        return
      end
      for _, win in ipairs(vim.fn.win_findbuf(ev.buf)) do
        M.apply(win)
      end
    end,
  })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    callback = function(ev)
      if managed(ev.buf) then
        for _, win in ipairs(vim.fn.win_findbuf(ev.buf)) do
          set_prose(win, ev.buf)
        end
      end
    end,
  })
end

return M
