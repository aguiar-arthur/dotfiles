local call = require("dotfiles.call")

local function key(lhs, rhs, desc, mode)
  return { lhs, rhs, desc = desc, mode = mode }
end

local function words_jump(direction)
  return function()
    Snacks.words.jump(direction * vim.v.count1)
  end
end

local hide_keys = {
  hide_slash = { "<c-/>", "hide", mode = "t", desc = "Hide terminal" },
  hide_underscore = { "<c-_>", "hide", mode = "t", desc = "Hide terminal" },
}
local float_terminal = {
  count = 1,
  win = vim.tbl_extend("force", require("dotfiles.ui.float").win("Terminal"), { keys = hide_keys }),
}
local bottom_terminal = { count = 2, win = { position = "bottom", height = 15, keys = hide_keys } }
local right_terminal = { count = 3, win = { position = "right", width = 60, keys = hide_keys } }

return {
  "folke/snacks.nvim",
  priority = 1000,
  lazy = false,

  opts = {
    bigfile = { enabled = true },
    dashboard = {
      enabled = true,
      width = 70,
      sections = {
        {
          section = "terminal",
          cmd = "bash " .. vim.fn.shellescape(vim.fn.stdpath("config") .. "/dashboard/clock.sh"),
          ttl = 0,
          height = 11,
          width = 70,
          align = "center",
          padding = 1,
        },
        { section = "keys", gap = 1, padding = 1 },
        { section = "startup" },
      },
    },
    -- why: nvim -d on two folders (git difftool -d) needs them for :DiffTool
    explorer = { enabled = true, replace_netrw = not vim.tbl_contains(vim.v.argv, "-d") },
    image = {
      math = { latex = { font_size = require("config.settings").math.font_size } },
    },
    indent = { enabled = true, chunk = { enabled = true } },
    input = { enabled = true },
    notifier = { enabled = true, timeout = 3000, margin = { top = 1, right = 2, bottom = 0 } },
    picker = {
      enabled = true,
      layout = { layout = { backdrop = 60 } },
      sources = {
        explorer = { hidden = true, ignored = false },
        files = { hidden = true },
        grep = { hidden = true },
        lsp_references = { auto_confirm = false },
      },
      win = {
        input = { keys = { ["<c-j>"] = false, ["<c-k>"] = false } },
        list = { keys = { ["<c-j>"] = false, ["<c-k>"] = false } },
      },
    },
    quickfile = { enabled = true },
    scroll = { enabled = true, animate = { duration = { step = 10, total = 100 } } },
    scope = { enabled = true },
    statuscolumn = { enabled = true },
    terminal = { enabled = true },
    words = { enabled = true },
  },
  keys = {
    key("<leader>op", call("snacks.explorer", "open"), "Toggle file tree"),
    key("<leader>of", call("snacks.explorer", "reveal"), "Find file in tree"),
    key("<leader>on", call("snacks.notifier", "show_history"), "Notification history"),
    key("<leader>od", call("snacks.dashboard", "open"), "Dashboard"),

    key("<leader>ff", call("snacks.picker", "smart"), "Find files (smart)"),
    key("<leader>fF", call("snacks.picker", "files", { ignored = true }), "Find files (all)"),
    key("<leader>fg", call("snacks.picker", "grep"), "Live grep"),
    key("<leader>fw", call("snacks.picker", "grep_word"), "Grep word / selection", { "n", "x" }),
    key("<leader>fr", call("snacks.picker", "recent"), "Recent files"),
    key(
      "<leader>fc",
      call("snacks.picker", "files", { cwd = vim.fn.stdpath("config") }),
      "Neovim config files"
    ),
    key("<leader>fh", call("snacks.picker", "help"), "Help pages"),
    key("<leader>fk", call("snacks.picker", "keymaps"), "Keymaps"),
    key("<leader>fu", "<cmd>Undotree<CR>", "Undo tree"),
    key("<leader>fC", call("snacks.picker", "colorschemes"), "Colorschemes"),
    key("<leader>fR", call("snacks.picker", "resume"), "Resume last picker"),
    key("<leader>f/", call("snacks.picker", "lines"), "Search in buffer"),
    key("<leader>fm", call("snacks.picker", "marks"), "Marks"),
    key("<leader>fp", call("snacks.picker", "projects"), "Projects"),
    key("<leader>bb", call("snacks.picker", "buffers"), "List buffers"),

    key("<leader>dx", call("snacks.picker", "diagnostics"), "Diagnostics (project)"),
    key("<leader>dd", call("snacks.picker", "diagnostics_buffer"), "Diagnostics (this file)"),
    key("<leader>dq", call("snacks.picker", "qflist"), "Quickfix list"),
    key("<leader>dl", call("snacks.picker", "loclist"), "Location list"),

    key("<leader>tf", call("snacks.terminal", "toggle", nil, float_terminal), "Float terminal"),
    key(
      "<leader>th",
      call("snacks.terminal", "toggle", nil, bottom_terminal),
      "Horizontal terminal"
    ),
    key("<leader>tv", call("snacks.terminal", "toggle", nil, right_terminal), "Vertical terminal"),

    key("]r", words_jump(1), "Next reference"),
    key("[r", words_jump(-1), "Previous reference"),
  },
  init = call("dotfiles.toggles", "map_when_loaded"),
}
