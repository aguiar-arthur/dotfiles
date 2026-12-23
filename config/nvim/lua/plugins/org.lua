local function dir()
  return vim.fn.expand(require("config.settings").org.dir)
end

local function in_folder(pick)
  return function()
    require("dotfiles.org.folder").in_folder(dir(), pick)
  end
end

local function action(name)
  return function()
    require("orgmode").action(name)
  end
end

return {
  {
    "nvim-orgmode/orgmode",
    ft = "org",
    cmd = "Org",
    keys = {
      { "<leader>na", action("agenda.prompt"), desc = "Org agenda" },
      { "<leader>nc", action("capture.prompt"), desc = "Org capture" },
      {
        "<leader>nf",
        in_folder(function(cwd)
          Snacks.picker.files({ cwd = cwd, ft = "org" })
        end),
        desc = "Find org file",
      },
      {
        "<localleader>mc",
        function()
          require("dotfiles.org").clear_formulas()
        end,
        ft = "org",
        desc = "Clear the formula cache",
      },
      {
        "]k",
        function()
          require("dotfiles.org.blocks").jump_block(true)
        end,
        mode = { "n", "x", "o" },
        ft = "org",
        desc = "Next block",
      },
      {
        "[k",
        function()
          require("dotfiles.org.blocks").jump_block(false)
        end,
        mode = { "n", "x", "o" },
        ft = "org",
        desc = "Previous block",
      },
      {
        "<leader>ng",
        in_folder(function(cwd)
          Snacks.picker.grep({ cwd = cwd, glob = "*.org" })
        end),
        desc = "Grep org files",
      },
    },
    config = function(_, opts)
      require("orgmode").setup(opts)
      require("dotfiles.org").setup_math()
    end,
    opts = function()
      return {
        org_agenda_files = dir() .. "/**/*",
        org_default_notes_file = dir() .. "/refile.org",
        org_startup_indented = true,
        org_hide_emphasis_markers = true,
        org_highlight_latex_and_related = "native",
        org_ellipsis = " ▾",
        org_todo_keywords = { "TODO", "NEXT", "WAIT", "|", "DONE", "CANCELED" },
        org_todo_keyword_faces = {
          NEXT = ":foreground #ffb86c :weight bold",
          WAIT = ":foreground #f1fa8c :weight bold",
          CANCELED = ":foreground #6272a4 :weight bold",
        },
        org_capture_templates = {
          t = { description = "Task", template = "* TODO %?\n  %u" },
          d = { description = "Task on a date", template = "* TODO %?\n  SCHEDULED: %^t" },
          n = { description = "Note", template = "* %?\n  %u" },
          i = {
            description = "Idea",
            template = "* %?\n  %u",
            target = dir() .. "/ideas.org",
          },
          j = {
            description = "Journal",
            template = "* %?\n  %u",
            target = dir() .. "/journal.org",
            datetree = true,
          },
        },
        mappings = {
          prefix = "<LocalLeader>",
          global = { org_agenda = false, org_capture = false },
        },
      }
    end,
  },

  {
    "aguiar-arthur/org-present.nvim",
    ft = "org",
    cmd = "OrgPresent",
    keys = {
      {
        "<localleader>p",
        function()
          require("org-present").start()
        end,
        ft = "org",
        desc = "Present the slides",
      },
    },
    opts = function()
      local org = require("config.settings").org
      return {
        width = org.present_width,
        margin = org.present_margin,
        title_font = org.present_title_font,
        math_scale = org.present_math_scale,
        tables = true,
        keys = { run = { "<localleader>be" }, clear = { "<localleader>bc" } },
      }
    end,
  },

  {
    "michaelb/sniprun",
    build = "sh install.sh",
    cmd = { "SnipRun", "SnipClose", "SnipReset" },
    keys = {
      {
        "<localleader>be",
        function()
          require("dotfiles.org.run").run_block()
        end,
        ft = "org",
        desc = "Run code block",
      },
      {
        "<localleader>be",
        function()
          require("dotfiles.org.run").run_selection()
        end,
        mode = "x",
        ft = "org",
        desc = "Run selection",
      },
      { "<localleader>bc", "<cmd>SnipClose<CR>", ft = "org", desc = "Clear results" },
    },
    opts = {
      display = { "Api" },
      selected_interpreters = { "Lua_nvim" },
    },
    config = function(_, opts)
      require("sniprun").setup(opts)
      require("dotfiles.org").setup_run()
    end,
  },
}
