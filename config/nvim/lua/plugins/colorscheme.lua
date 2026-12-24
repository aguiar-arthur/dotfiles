return {
  "Mofiqul/dracula.nvim",
  lazy = false,
  priority = 1000,
  opts = {
    italic_comment = true,

    overrides = function(colors)
      return require("dotfiles.ui.theme").overrides(colors)
    end,
  },
  config = function(_, opts)
    require("dracula").setup(opts)
    local name = require("config.settings").colorscheme
    if not pcall(vim.cmd.colorscheme, name) then
      vim.notify(("Colorscheme %s not found, using dracula"):format(name), vim.log.levels.WARN)
      vim.cmd.colorscheme("dracula")
    end
  end,
}
