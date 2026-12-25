local call = require("dotfiles.call")

local function move(direction, query)
  return call("nvim-treesitter-textobjects.move", direction, query, "textobjects")
end

return {

  {
    "christoomey/vim-tmux-navigator",
    cmd = { "TmuxNavigateLeft", "TmuxNavigateDown", "TmuxNavigateUp", "TmuxNavigateRight" },
    init = function()
      vim.g.tmux_navigator_no_mappings = 1
    end,
    keys = {
      { "<C-h>", "<cmd>TmuxNavigateLeft<CR>", desc = "Window or tmux pane left" },
      { "<C-j>", "<cmd>TmuxNavigateDown<CR>", desc = "Window or tmux pane below" },
      { "<C-k>", "<cmd>TmuxNavigateUp<CR>", desc = "Window or tmux pane above" },
      { "<C-l>", "<cmd>TmuxNavigateRight<CR>", desc = "Window or tmux pane right" },
    },
  },

  {
    "folke/flash.nvim",
    event = "VeryLazy",
    opts = {},
    keys = {
      {
        "s",
        mode = { "n", "x", "o" },
        call("flash", "jump"),
        desc = "Flash",
      },
      {
        "S",
        mode = { "n", "x", "o" },
        call("flash", "treesitter"),
        desc = "Flash treesitter",
      },
      {
        "r",
        mode = "o",
        call("flash", "remote"),
        desc = "Remote flash",
      },
      {
        "<c-s>",
        mode = "c",
        call("flash", "toggle"),
        desc = "Toggle flash search",
      },
    },
  },

  {
    "nvim-mini/mini.ai",
    event = "VeryLazy",
    dependencies = { { "nvim-treesitter/nvim-treesitter-textobjects", branch = "main" } },
    opts = function()
      local ai = require("mini.ai")
      return {
        n_lines = 500,
        custom_textobjects = {
          f = ai.gen_spec.treesitter({ a = "@function.outer", i = "@function.inner" }),
          c = ai.gen_spec.treesitter({ a = "@class.outer", i = "@class.inner" }),
          u = ai.gen_spec.function_call(),
        },
      }
    end,
  },

  {
    "nvim-treesitter/nvim-treesitter-textobjects",
    branch = "main",
    keys = {
      {
        "]f",
        move("goto_next_start", "@function.outer"),
        mode = { "n", "x", "o" },
        desc = "Next function",
      },
      {
        "[f",
        move("goto_previous_start", "@function.outer"),
        mode = { "n", "x", "o" },
        desc = "Previous function",
      },
      {
        "]a",
        move("goto_next_start", "@parameter.inner"),
        mode = { "n", "x", "o" },
        desc = "Next argument",
      },
      {
        "[a",
        move("goto_previous_start", "@parameter.inner"),
        mode = { "n", "x", "o" },
        desc = "Previous argument",
      },
    },
  },

  {
    "MagicDuck/grug-far.nvim",
    cmd = "GrugFar",
    opts = {},
    keys = {
      {
        "<leader>r",
        function()
          require("grug-far").open({ prefills = { search = vim.fn.expand("<cword>") } })
        end,
        desc = "Replace in project",
      },
      { "<leader>r", ":GrugFar<CR>", mode = "x", desc = "Replace selection in project" },
      {
        "<leader>R",
        function()
          require("grug-far").open({
            engine = "astgrep",
            prefills = { search = vim.fn.expand("<cword>") },
          })
        end,
        desc = "Structural replace in project (ast-grep)",
      },
      {
        "<leader>R",
        ":GrugFar astgrep<CR>",
        mode = "x",
        desc = "Structural replace of the selection (ast-grep)",
      },
    },
  },

  {
    "nvim-mini/mini.surround",
    event = "VeryLazy",
    opts = {
      mappings = {
        add = "gsa",
        delete = "gsd",
        find = "gsf",
        find_left = "gsF",
        highlight = "gsh",
        replace = "gsr",
      },
    },
  },

  {
    "nvim-mini/mini.pairs",
    event = "VeryLazy",
    opts = {
      modes = { insert = true, command = false, terminal = false },

      mappings = { ["`"] = false },
    },
  },

  {
    "folke/todo-comments.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    event = { "BufReadPost", "BufNewFile" },
    opts = {},
    keys = {
      {
        "]t",
        call("todo-comments", "jump_next"),
        desc = "Next todo",
      },
      {
        "[t",
        call("todo-comments", "jump_prev"),
        desc = "Previous todo",
      },
      { "<leader>dt", call("snacks.picker", "todo_comments"), desc = "Todos (project)" },
    },
  },

  {
    "folke/persistence.nvim",
    -- why: a git difftool diff or a script in the repository would overwrite its session
    cond = require("dotfiles.session").wanted(vim.v.argv),
    event = "BufReadPre",
    opts = {},
    keys = {
      {
        "<leader>Sr",
        call("persistence", "load"),
        desc = "Restore session (cwd)",
      },
      {
        "<leader>Sl",
        call("persistence", "load", { last = true }),
        desc = "Restore last session",
      },
      {
        "<leader>Ss",
        call("persistence", "select"),
        desc = "Select session",
      },
      {
        "<leader>Sd",
        call("persistence", "stop"),
        desc = "Don't save this session",
      },
    },
  },
}
