return {
  {
    "lervag/vimtex",
    lazy = false,
    init = function()
      local g = vim.g

      g.vimtex_compiler_latexmk = {
        options = { "-verbose", "-file-line-error", "-interaction=nonstopmode" },
        aux_dir = function(info)
          return require("dotfiles.lang.latex").aux_dir(info)
        end,
      }

      g.vimtex_fold_enabled = 1
      g.vimtex_fold_types = {
        items = { enabled = 0 },
        envs = { enabled = 0 },
        env_options = { enabled = 0 },
        cmd_multi = { enabled = 0 },
      }

      g.vimtex_quickfix_open_on_warning = 0
      g.vimtex_quickfix_ignore_filters = {
        "Underfull \\\\hbox",
        "Overfull \\\\hbox",
        "Underfull \\\\vbox",
        "Overfull \\\\vbox",
        "LaTeX Font Warning: Font shape",
      }

      g.vimtex_toc_config = {
        split_pos = "vert topleft",
        split_width = 40,
        show_help = 0,
        mode = 2,
      }
      g.vimtex_syntax_conceal = { spacing = 0, math_bounds = 0 }

      g.vimtex_imaps_enabled = 0
      g.vimtex_mappings_disable = { i = { "]]" } }

      g.vimtex_complete_enabled = 0
    end,
  },
}
