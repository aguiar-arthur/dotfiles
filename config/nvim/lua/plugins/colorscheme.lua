return {
  {
    "Mofiqul/dracula.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      italic_comment = true,
    },
    config = function(_, opts)
      require("dracula").setup(opts)
      require("dotfiles.ui.theme").setup()
      local name = require("config.settings").colorscheme
      if not pcall(vim.cmd.colorscheme, name) then
        vim.notify(("Colorscheme %s not found, using dracula"):format(name), vim.log.levels.WARN)
        vim.cmd.colorscheme("dracula")
      end
    end,
  },

  { "sainnhe/everforest", lazy = true },

  { "craftzdog/solarized-osaka.nvim", lazy = true },
}
