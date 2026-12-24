local call = require("dotfiles.call")

local tall = {
  layout = {
    backdrop = 60,
    width = 0.92,
    height = 0.9,
    box = "vertical",
    border = true,
    title = "{title} {live} {flags}",
    title_pos = "center",
    { win = "input", height = 1, border = "bottom" },
    { win = "list", height = 0.3, border = "none" },
    { win = "preview", title = "{preview}", border = "top" },
  },
}

-- why: Snacks' Enter checks the commit out; reading it is what the log is for
local log = { layout = tall, confirm = "focus_preview" }

return {

  {
    "folke/snacks.nvim",
    keys = {
      { "<leader>gg", call("snacks.lazygit", "open"), desc = "Lazygit" },
      { "<leader>gl", call("snacks.picker", "git_log"), desc = "Git log (Enter reads the commit)" },
      { "<leader>gt", call("snacks.picker", "git_status"), desc = "Changed files" },
      {
        "<leader>gD",
        call(
          "snacks.terminal",
          "open",
          "git difftool -d",
          { win = require("dotfiles.ui.float").win("Diff") }
        ),
        desc = "Diff every change side by side",
      },
      {
        "<leader>gO",
        call("snacks.gitbrowse", "open"),
        mode = { "n", "x" },
        desc = "Open in browser",
      },
      { "<leader>gP", call("snacks.picker", "gh_pr"), desc = "Pull requests" },
      {
        "<leader>gn",
        call(
          "snacks.picker",
          "gh_pr",
          { search = "review-requested:@me", title = "Waiting on my review" }
        ),
        desc = "Pull requests waiting on my review",
      },
    },
    opts = {
      lazygit = { enabled = true, win = require("dotfiles.ui.float").win("Lazygit") },
      picker = {
        previewers = { diff = { wo = { wrap = false } } },
        sources = {
          git_status = { layout = tall },
          git_log = log,
          git_log_file = log,
          git_log_line = log,
        },
      },
    },
  },

  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      attach_to_untracked = true,
      signs = {
        add = { text = "│" },
        change = { text = "│" },
        delete = { text = "_" },
        topdelete = { text = "‾" },
        changedelete = { text = "~" },
        untracked = { text = "┆" },
      },
      on_attach = call("dotfiles.git", "attach"),
    },
  },
}
