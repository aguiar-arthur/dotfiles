local T = dofile(vim.env.DOT .. "/tests/lib.lua")

local root = T.dir({
  ["a.txt"] = { "one", "two", "three", "four", "five" },
  ["b.txt"] = { "before" },
})

T.case("yank highlight", function()
  vim.cmd("edit " .. root .. "/a.txt")
  vim.api.nvim_feedkeys("yy", "tx", false)
  local ns = vim.api.nvim_get_namespaces()["nvim.hl.events"]
  T.eq(
    "a yank is highlighted",
    ns ~= nil and #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) > 0,
    true
  )
end)

T.case("last line", function()
  vim.cmd("edit " .. root .. "/a.txt")
  vim.api.nvim_win_set_cursor(0, { 4, 0 })
  vim.cmd("edit " .. root .. "/b.txt")
  local a = vim.fn.bufnr(root .. "/a.txt")
  vim.cmd("bunload " .. a)
  vim.cmd("edit " .. root .. "/a.txt")
  T.eq("reopening a file goes back to the last line", vim.api.nvim_win_get_cursor(0)[1], 4)
end)

T.case("q closes the whole-file blame", function()
  vim.cmd("enew | vsplit | enew")
  local blame = vim.api.nvim_get_current_win()
  vim.bo.filetype = "gitsigns-blame"
  vim.fn.maparg("q", "n", false, true).callback()
  T.eq("q closes the blame window, it would start a macro", vim.api.nvim_win_is_valid(blame), false)
end)

T.case("q closes help", function()
  vim.cmd("help")
  local help = vim.api.nvim_get_current_win()
  T.eq("help is left out of the buffer list", vim.bo.buflisted, false)
  vim.fn.maparg("q", "n", false, true).callback()
  T.eq("q closes the help window", vim.api.nvim_win_is_valid(help), false)
end)

T.case("new folders", function()
  local deep = root .. "/new/deep/c.txt"
  vim.cmd("edit " .. deep)
  vim.cmd("silent write")
  T.eq("writing creates missing folders", vim.uv.fs_stat(deep) ~= nil, true)
end)

T.case("resize", function()
  vim.cmd("vsplit")
  vim.cmd("vertical resize 10")
  vim.cmd("tabnew")
  vim.api.nvim_exec_autocmds("VimResized", {})
  T.eq("resizing stays on the current tab", vim.fn.tabpagenr(), 2)
  vim.cmd("tabprevious")
  local widths = vim.tbl_map(vim.api.nvim_win_get_width, vim.api.nvim_tabpage_list_wins(0))
  T.eq("resizing evens out the windows of every tab", math.abs(widths[1] - widths[2]) <= 1, true)
end)

T.case("cursorline and winbar", function()
  local windows = require("dotfiles.windows")
  vim.cmd("only | edit " .. root .. "/a.txt")
  local first = vim.api.nvim_get_current_win()
  vim.cmd("vsplit")
  local second = vim.api.nvim_get_current_win()
  T.eq("the active window has the cursorline", vim.wo[second].cursorline, true)
  T.eq("an inactive window loses the cursorline", vim.wo[first].cursorline, false)
  T.eq("a file window shows its path in the winbar", vim.wo[second].winbar, windows.file_bar())
  local float = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {
    relative = "editor",
    row = 1,
    col = 1,
    width = 10,
    height = 3,
  })
  T.eq("a float gets no winbar", vim.wo[float].winbar, "")
  vim.api.nvim_win_close(float, true)
  vim.cmd("split | terminal")
  T.eq("a terminal split from a file window has no winbar", vim.wo.winbar, "")
  vim.cmd("bwipeout!")
  vim.cmd("terminal")
  T.eq("a terminal opened in a file window drops its winbar", vim.wo.winbar, "")
  vim.cmd("bwipeout!")
end)

T.case("quitting beside the file tree", function()
  local windows = require("dotfiles.windows")
  local closed = 0
  T.stub(Snacks.picker, "get", function()
    return {
      {
        close = function()
          closed = closed + 1
        end,
      },
    }
  end)
  vim.cmd("only | enew")
  local main = vim.api.nvim_get_current_win()
  local function tree()
    vim.cmd("topleft vsplit | enew")
    vim.bo.buftype = "nofile"
    vim.bo.filetype = "snacks_picker_list"
    local win = vim.api.nvim_get_current_win()
    vim.api.nvim_set_current_win(main)
    return win
  end
  local side = tree()
  windows.quit_pre(main)
  T.eq(
    "quitting the last file window closes the file tree with it",
    { closed, vim.api.nvim_win_is_valid(side) },
    { 1, false }
  )
  vim.cmd("botright copen")
  local list = vim.api.nvim_get_current_win()
  windows.quit_pre(list)
  T.eq("quitting the quickfix closes only it", vim.api.nvim_win_is_valid(main), true)
  vim.api.nvim_set_current_win(main)
  windows.quit_pre(main)
  T.eq(
    "the quickfix, help and terminals go with the last file window too",
    vim.api.nvim_win_is_valid(list),
    false
  )
  side = tree()
  vim.t.review = true
  windows.quit_pre(main)
  T.eq("a review's tab is left alone", vim.api.nvim_win_is_valid(side), true)
  vim.t.review = nil
  vim.cmd("split")
  vim.api.nvim_set_current_win(main)
  windows.quit_pre(main)
  T.eq(
    "quitting beside another file window keeps the tree",
    { closed, vim.api.nvim_win_is_valid(side) },
    { 2, true }
  )
  vim.cmd("only")
end)

T.case("welcome screen", function()
  local opened, opts = 0, nil
  T.stub(Snacks, "dashboard", function(given)
    opened, opts = opened + 1, given
    vim.bo.filetype = "snacks_dashboard"
  end)
  vim.cmd("only | silent! %bwipeout!")
  vim.wait(100)
  opened = 0
  vim.cmd("edit " .. root .. "/a.txt")
  vim.cmd("enew")
  vim.cmd("bdelete " .. vim.fn.bufnr(root .. "/a.txt"))
  vim.wait(200, function()
    return opened > 0
  end)
  T.eq("closing the last file shows the welcome screen", opened, 1)
  T.eq(
    "the welcome screen takes the empty window, not a float over it",
    opts and { opts.win, opts.buf },
    { vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf() }
  )
  vim.cmd("edit " .. root .. "/a.txt")
  vim.cmd("enew")
  vim.cmd("bdelete")
  vim.wait(100)
  T.eq("closing a buffer beside another file keeps it", opened, 1)
  vim.cmd("only | silent! %bwipeout!")
  vim.cmd("vsplit")
  require("dotfiles.windows").welcome()
  T.eq("an empty buffer left in two windows gets one welcome screen", #vim.tbl_filter(function(w)
    return vim.api.nvim_win_get_config(w).relative == ""
  end, vim.api.nvim_tabpage_list_wins(0)), 1)
end)

local changed_on_disk = false
T.case("focus reload, the change on disk", function()
  vim.cmd("tabonly | only | edit " .. root .. "/b.txt")
  vim.fn.writefile({ "after" }, root .. "/b.txt")
  local later = os.time() + 10
  vim.uv.fs_utime(root .. "/b.txt", later, later)
  vim.api.nvim_exec_autocmds("FocusGained", {})
  changed_on_disk = true
end)

require("lazy").load({ plugins = { "which-key.nvim" } })
vim.cmd("edit " .. root .. "/b.txt")
vim.defer_fn(function()
  T.case("focus reload", function()
    if changed_on_disk then
      T.eq("focus reloads a file changed on disk", vim.fn.getline(1), "after")
    end
  end)

  T.case("which-key follows the buffer after a window shows another", function()
    T.eq(
      "which-key has loaded",
      vim.wait(1000, function()
        return require("which-key.config").loaded
      end, 20),
      true
    )
    local Buf = require("which-key.buf")
    vim.cmd("edit " .. root .. "/a.txt")
    local real = vim.api.nvim_get_current_buf()
    local hud = vim.api.nvim_create_buf(false, true)
    local win = vim.api.nvim_open_win(hud, false, {
      relative = "editor",
      row = 0,
      col = 0,
      width = 10,
      height = 2,
    })
    vim.api.nvim_win_set_buf(win, vim.api.nvim_create_buf(false, true))
    vim.wait(200)
    Buf.clear({ buf = real })
    local function trigger()
      for _, map in ipairs(vim.api.nvim_buf_get_keymap(real, "n")) do
        if map.lhs == " " then
          return true
        end
      end
      return false
    end
    T.eq(
      "the leader's trigger comes back in the buffer the window was left for",
      vim.wait(1000, trigger, 20),
      true
    )
    vim.api.nvim_win_close(win, true)
  end)
  T.done()
end, 100)
