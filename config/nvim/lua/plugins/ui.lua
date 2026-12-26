local call = require("dotfiles.call")

local function outside_org(name, in_org)
  return function()
    return vim.startswith(vim.bo.filetype, "org") and in_org or name
  end
end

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
    init = call("dotfiles.ui.statusline", "hide_on_dashboard"),
    opts = function()
      return { content = { active = require("dotfiles.ui.statusline").active } }
    end,
    config = function(_, opts)
      require("mini.statusline").setup(opts)
      require("dotfiles.ui.statusline").setup()
    end,
  },

  {
    "Bekaboo/dropbar.nvim",
    event = { "BufReadPost", "BufNewFile" },
    opts = function()
      return { bar = { enable = require("dotfiles.ui.windows").wants_bar } }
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
        { "<leader>b", group = "buffer" },
        { "<leader>c", group = "copy / share", mode = { "n", "x" } },
        { "<leader>d", group = "diagnostics" },
        { "<leader>f", group = "file/find", mode = { "n", "x" } },
        { "<leader>g", group = "git", mode = { "n", "x" } },
        { "<leader>gv", group = "compare" },
        { "<leader>l", group = "lsp", mode = { "n", "x" } },
        { "<leader>m", group = "project command" },
        { "<leader>n", group = "org" },
        { "<leader>o", group = "open/toggle" },
        { "<leader>S", group = "session" },
        {
          "<leader>t",
          group = "terminal [inside: C-/ hides, Esc Esc leaves (or C-\\ C-n), Space b d ends]",
        },
        { "<leader>u", group = "ui toggles" },
        { "Q", desc = "Add or remove a cursor", mode = { "n", "x" } },
        { "gQ", desc = "Bring the last cursors back" },
        { "zq", desc = "A cursor at every place a motion reaches", mode = { "n", "x" } },
        { "<localleader>d", group = outside_org("debug", "date type") },
        { "<localleader>t", group = outside_org("tests", "set tags") },
      },
    },
  },
}
