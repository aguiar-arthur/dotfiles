local call = require("dotfiles.call")

local dir = require("dotfiles.org.folder").dir

local function action(name)
  return call("orgmode", "action", name)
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
        call("dotfiles.org.folder", "pick", "files", { ft = "org" }),
        desc = "Find org file",
      },
      {
        "<localleader>mc",
        call("dotfiles.org", "clear_formulas"),
        ft = "org",
        desc = "Clear the formula cache",
      },
      {
        "]k",
        call("dotfiles.org.blocks", "jump_block", true),
        mode = { "n", "x", "o" },
        ft = "org",
        desc = "Next block",
      },
      {
        "[k",
        call("dotfiles.org.blocks", "jump_block", false),
        mode = { "n", "x", "o" },
        ft = "org",
        desc = "Previous block",
      },
      {
        "<leader>ng",
        call("dotfiles.org.folder", "pick", "grep", { glob = "*.org" }),
        desc = "Grep org files",
      },
    },
    config = function(_, opts)
      require("orgmode").setup(opts)
      require("dotfiles.org").setup_math()
    end,
    opts = function()
      return {
        org_agenda_files = require("dotfiles.org.folder").agenda(),
        org_default_notes_file = dir() .. "/inbox.org",
        org_startup_indented = true,
        org_hide_emphasis_markers = true,
        org_highlight_latex_and_related = "native",
        org_ellipsis = " ▾",
        org_log_into_drawer = "LOGBOOK",
        org_edit_src_filetype_map = {
          clj = "clojure",
          python3 = "python",
          rb = "ruby",
          rs = "rust",
          yml = "yaml",
          zsh = "bash",
        },
        org_agenda_custom_commands = {
          d = {
            description = "Dashboard: today, next, waiting, not planned",
            types = {
              {
                type = "agenda",
                org_agenda_overriding_header = "Today and overdue",
                org_agenda_span = "day",
              },
              { type = "tags_todo", match = "/NEXT", org_agenda_overriding_header = "Next" },
              { type = "tags_todo", match = "/WAIT", org_agenda_overriding_header = "Waiting" },
              {
                type = "tags_todo",
                match = "/TODO",
                org_agenda_overriding_header = "Not planned",
                org_agenda_todo_ignore_scheduled = "all",
                org_agenda_todo_ignore_deadlines = "all",
              },
            },
          },
        },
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
        call("org-present", "start"),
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
        call("dotfiles.org.run", "run_block"),
        ft = "org",
        desc = "Run code block",
      },
      {
        "<localleader>be",
        call("dotfiles.org.run", "run_selection"),
        mode = "x",
        ft = "org",
        desc = "Run selection",
      },
      {
        "<localleader>bw",
        call("dotfiles.org.run", "write_block"),
        ft = "org",
        desc = "Run code block, write its results",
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
