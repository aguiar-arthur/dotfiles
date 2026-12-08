return {

  {
    "nvim-mini/mini.icons",
    lazy = true,
    opts = {},
    init = function()
      package.preload["nvim-web-devicons"] = function()
        require("mini.icons").mock_nvim_web_devicons()
        return package.loaded["nvim-web-devicons"]
      end
    end,
  },

  {
    "nvim-mini/mini.statusline",
    event = "VeryLazy",
    init = function()
      require("dotfiles.statusline").hide_on_dashboard()
    end,
    opts = function()
      return { content = { active = require("dotfiles.statusline").active } }
    end,
    config = function(_, opts)
      require("mini.statusline").setup(opts)
      require("dotfiles.statusline").setup()
    end,
  },

  {
    "Bekaboo/dropbar.nvim",
    event = { "BufReadPost", "BufNewFile" },
    opts = function()
      return { bar = { enable = require("dotfiles.windows").wants_bar } }
    end,
  },

  {
    "sphamba/smear-cursor.nvim",
    event = "VeryLazy",
    opts = function()
      return {
        enabled = require("config.settings").smear_cursor,
        time_interval = 7,
        trailing_stiffness = 0.15,
        trailing_exponent = 1.5,
        trailing_stiffness_insert_mode = 0.15,
        max_length = 40,
        damping = 0.95,
        damping_insert_mode = 0.95,
        distance_stop_animating = 0.1,
      }
    end,
  },

  {
    "HiPhish/rainbow-delimiters.nvim",
    event = { "BufReadPre", "BufNewFile" },
    init = function()
      vim.g.rainbow_delimiters = {
        highlight = {
          "RainbowDelimiterViolet",
          "RainbowDelimiterCyan",
          "RainbowDelimiterGreen",
          "RainbowDelimiterOrange",
          "RainbowDelimiterYellow",
          "RainbowDelimiterRed",
        },
      }
    end,
  },

  {
    "nvim-treesitter/nvim-treesitter-context",
    event = { "BufReadPost", "BufNewFile" },
    opts = { max_lines = 3, multiline_threshold = 1, mode = "cursor" },
  },

  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      preset = "modern",
      delay = 300,
      spec = {
        { "<leader>a", group = "ai (Claude Code)", mode = { "n", "x" } },
        { "<leader>b", group = "buffer" },
        { "<leader>c", group = "copy / share", mode = { "n", "x" } },
        { "<leader>d", group = "diagnostics" },
        { "<leader>f", group = "file/find", mode = { "n", "x" } },
        { "<leader>g", group = "git", mode = { "n", "x" } },
        { "<leader>gm", group = "merge conflict (review)" },
        { "<leader>gv", group = "compare" },
        { "<leader>l", group = "lsp", mode = { "n", "x" } },
        { "<leader>n", group = "notes" },
        { "<leader>o", group = "open/toggle" },
        { "<leader>S", group = "session" },
        {
          "<leader>t",
          group = "terminal [inside: C-/ hides, Esc Esc leaves (or C-\\ C-n), Space b d ends]",
        },
        { "<leader>u", group = "ui toggles" },
        { "<localleader>d", group = "debug" },
        { "<localleader>t", group = "tests" },
      },
    },
  },
}
