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
      {
        "<leader>nd",
        call("orgmode", "action", "agenda.open_by_key", "d"),
        desc = "Org dashboard",
      },
      { "<leader>nc", action("capture.prompt"), desc = "Org capture" },
      { "<leader>ns", call("dotfiles.org.notes", "capture"), desc = "Org subject note" },
      {
        "<leader>nf",
        call("dotfiles.org.folder", "pick", "files", { ft = "org" }),
        desc = "Find org file",
      },
      {
        "<localleader>mc",
        call("dotfiles.org.math", "clear"),
        ft = "org",
        desc = "Clear the formula cache",
      },
      {
        "<CR>",
        call("dotfiles.org.window", "open_item"),
        ft = "orgagenda",
        desc = "Open the item",
      },
      { "<leader>ny", call("dotfiles.org.year", "open"), desc = "Org year calendar" },
      { "<CR>", call("dotfiles.org.year", "open_item"), ft = "orgyear", desc = "Open the event" },
      { "f", call("dotfiles.org.year", "shift", 1), ft = "orgyear", desc = "Next year" },
      { "b", call("dotfiles.org.year", "shift", -1), ft = "orgyear", desc = "Previous year" },
      { ".", call("dotfiles.org.year", "shift", 0), ft = "orgyear", desc = "This year" },
      { "q", "<cmd>close<CR>", ft = "orgyear", desc = "Close" },
      { "<Esc>", "<cmd>close<CR>", ft = "orgyear", desc = "Close" },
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
      {
        "<localleader>lb",
        call("dotfiles.org.links", "backlinks"),
        ft = "org",
        desc = "Backlinks",
      },
    },
    config = function(_, opts)
      require("orgmode").setup(opts)
      require("dotfiles.org").setup()
    end,
    opts = function()
      local icons = require("dotfiles.ui.icons").AGENDA
      local function header(icon, text)
        return icon .. "  " .. text
      end
      return {
        win_split_mode = call("dotfiles.org.window", "open"),
        win_border = "rounded",
        org_agenda_block_separator = "─",
        org_agenda_files = require("dotfiles.org.folder").agenda(),
        org_default_notes_file = dir() .. "/inbox.org",
        org_startup_indented = true,
        org_hide_emphasis_markers = true,
        org_highlight_latex_and_related = "native",
        org_ellipsis = " ▾",
        org_log_into_drawer = "LOGBOOK",
        org_id_link_to_org_use_id = true,
        org_archive_location = dir() .. "/archive/%s::",
        org_agenda_skip_scheduled_if_done = true,
        org_agenda_skip_deadline_if_done = true,
        org_agenda_start_on_weekday = false,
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
            description = "Dashboard: today, next, waiting, not planned, inbox",
            types = {
              {
                type = "agenda",
                org_agenda_overriding_header = header(icons.today, "Today and overdue"),
                org_agenda_span = "day",
              },
              {
                type = "agenda",
                org_agenda_overriding_header = header(icons.upcoming, "Next 7 days"),
                org_agenda_span = 7,
                org_agenda_start_day = "+1d",
              },
              {
                type = "tags_todo",
                match = "/NEXT",
                org_agenda_overriding_header = header(icons.next, "Next"),
              },
              {
                type = "tags_todo",
                match = "/WAIT",
                org_agenda_overriding_header = header(icons.waiting, "Waiting"),
              },
              {
                type = "tags_todo",
                match = "/TODO",
                org_agenda_overriding_header = header(icons.unplanned, "Not planned"),
                org_agenda_todo_ignore_scheduled = "all",
                org_agenda_todo_ignore_deadlines = "all",
              },
              {
                type = "tags",
                match = 'CATEGORY="inbox"+LEVEL=1/-TODO-NEXT-WAIT-DONE-CANCELED',
                org_agenda_overriding_header = header(icons.inbox, "Inbox"),
              },
            },
          },
        },
        org_todo_keywords = { "TODO(t)", "NEXT(n)", "WAIT(w)", "|", "DONE(d)", "CANCELED(c)" },
        org_todo_keyword_faces = {
          NEXT = ":weight bold",
          WAIT = ":weight bold",
          CANCELED = ":weight bold",
        },
        org_capture_templates = {
          t = { description = "Task", template = "* TODO %?\n  %u" },
          d = { description = "Task on a date", template = "* TODO %?\n  SCHEDULED: %^t" },
          e = {
            description = "Event",
            template = "* %?\n  %^T",
            target = require("dotfiles.org.folder").calendar(),
          },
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
          agenda = {
            org_agenda_switch_to = false,
            org_agenda_goto = false,
            org_agenda_quit = { "q", "<Esc>" },
          },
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
