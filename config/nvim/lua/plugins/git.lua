local function git_action(module, name)
  return function(...)
    return require("dotfiles.git." .. module)[name](...)
  end
end

local picker = require("dotfiles.picker").open

local function compare_branches(name)
  return {
    all = true,
    confirm = git_action("compare", name),
    transform = git_action("compare", "not_current"),
  }
end

local function review(command, label)
  return function()
    require("dotfiles.git.review").expect(label)
    vim.cmd(command)
  end
end

return {

  {
    "folke/snacks.nvim",
    keys = {
      {
        "<leader>gg",
        function()
          Snacks.lazygit()
        end,
        desc = "Lazygit",
      },
      { "<leader>gl", picker("git_log"), desc = "Git log (Enter reviews the commit)" },
      { "<leader>gt", picker("git_status"), desc = "Changed files" },
      {
        "<leader>gO",
        git_action("view", "browse"),
        mode = { "n", "x" },
        desc = "Open in browser",
      },
      {
        "<leader>gvb",
        picker("git_branches", compare_branches("branch")),
        desc = "Compare with a branch",
      },
      {
        "<leader>gvf",
        picker("git_branches", compare_branches("file")),
        desc = "Compare this file with a branch",
      },
      { "<leader>gP", picker("gh_pr"), desc = "Review a pull request (pick it)" },
      {
        "<leader>gn",
        picker("gh_pr", { search = "review-requested:@me", title = "Waiting on my review" }),
        desc = "Pull requests waiting on my review",
      },
      {
        "<leader>gvo",
        git_action("pr", "comments"),
        desc = "Comments on this branch's pull request",
      },
    },
    opts = {
      lazygit = { enabled = true, win = require("dotfiles.float").win("Lazygit") },
      picker = {
        previewers = { diff = { wo = { wrap = false } } },
        sources = require("dotfiles.git.pickers").sources,
        actions = {
          confirm = git_action("jump", "confirm"),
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
      on_attach = git_action("signs", "attach"),
    },
  },

  {
    "esmuellert/codediff.nvim",
    cmd = "CodeDiff",
    init = function()
      require("dotfiles.git").watch_diff()
    end,
    build = ":CodeDiff install",
    keys = {
      {
        "<leader>gV",
        git_action("compare", "origin"),
        desc = "Review branch vs origin (again: only its commits, and back)",
      },
      {
        "<leader>gD",
        review("CodeDiff", "working tree"),
        desc = "Review working tree",
      },
      {
        "<leader>gC",
        review("CodeDiff --staged", "staged"),
        desc = "Review staged changes",
      },
      {
        "<leader>gd",
        review("CodeDiff file HEAD", "this file vs HEAD"),
        desc = "Review this file against HEAD",
      },
      {
        "<leader>gh",
        review("CodeDiff history %", "file history"),
        desc = "File history (review)",
      },
      {
        "<leader>gL",
        review(".CodeDiff history", "line history"),
        desc = "Line history (review)",
      },
      {
        "<leader>gL",
        function()
          require("dotfiles.git.review").expect("lines history")
          return ":CodeDiff history<CR>"
        end,
        mode = "x",
        expr = true,
        desc = "Lines history (review)",
      },
      { "<leader>gvv", ":CodeDiff ", desc = "Compare revisions (type them)" },
      {
        "<leader>gvc",
        git_action("compare", "commits"),
        desc = "Review the branch commit by commit",
      },
      { "<leader>gq", git_action("review", "close"), desc = "Close the review" },
      { "]u", git_action("explorer", "next_unseen"), desc = "Next file not seen in the review" },
      { "<leader>gH", git_action("hunks", "pick"), desc = "Hunks of the review (pick one)" },
      {
        "<leader>ah",
        git_action("hunks", "ask"),
        desc = "Ask Claude about the hunk of the review",
      },
      {
        "<leader>aV",
        git_action("compare", "ask"),
        desc = "Ask Claude to review this branch (vs origin)",
      },
      {
        "<leader>gx",
        git_action("explorer", "toggle_read"),
        desc = "Hide or show the files read in the review",
      },
      {
        "<leader>gw",
        git_action("view", "toggle_whitespace"),
        desc = "Toggle ignoring whitespace in reviews",
      },
    },
    opts = {
      highlights = { char_insert = "#3e7358", char_delete = "#7a4556" },
      diff = {
        cycle_hunks_across_files = true,
        compact = true,
        compute_moves = true,
        highlight_added_deleted_files = true,
        gutter_signs = { insert_text = "+", delete_text = "-" },
      },
      explorer = {
        auto_open_on_cursor = true,
        initial_focus = "modified",
        line_stats = { enabled = true, count_untracked = true },
        formatters = { file = git_action("explorer", "file_row") },
        view_mode = "tree",
        file_filter = {
          ignore = {
            ".git/**",
            ".jj/**",
            "*.lock",
            "package-lock.json",
            "pnpm-lock.yaml",
            "*.min.js",
            "*.min.css",
            "*.snap",
          },
        },
      },
      history = { date_format = "%Y-%m-%d" },
      keymaps = {
        view = {
          toggle_explorer = "<leader>op",
          focus_explorer = "<leader>gE",
          open_in_prev_tab = "gf",
          toggle_stage = "<leader>ga",
          stage_hunk = false,
          unstage_hunk = "<leader>gu",
          discard_hunk = false,
          toggle_layout = "<leader>gi",
          toggle_compact = "<leader>gz",
          align_move = "<leader>gM",
        },
        conflict = {
          accept_incoming = "<leader>gmt",
          accept_current = "<leader>gmo",
          accept_both = "<leader>gmb",
          discard = "<leader>gmx",
          accept_all_incoming = false,
          accept_all_current = false,
          accept_all_both = false,
          discard_all = false,
        },
      },
    },
    config = function(_, opts)
      require("codediff").setup(opts)
      require("dotfiles.git").setup()
    end,
  },
}
