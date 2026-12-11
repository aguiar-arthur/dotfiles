local function dir()
  return vim.fn.expand(require("config.settings").org.dir)
end

local function in_folder(pick)
  return function()
    require("dotfiles.org").in_folder(dir(), pick)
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
        "]k",
        function()
          require("dotfiles.org").jump_block(true)
        end,
        mode = { "n", "x", "o" },
        ft = "org",
        desc = "Next block",
      },
      {
        "[k",
        function()
          require("dotfiles.org").jump_block(false)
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
    opts = function()
      return {
        org_agenda_files = dir() .. "/**/*",
        org_default_notes_file = dir() .. "/refile.org",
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
    init = function()
      vim.api.nvim_create_autocmd("User", {
        group = vim.api.nvim_create_augroup("user_present_smear", { clear = true }),
        pattern = { "OrgPresentEnter", "OrgPresentLeave" },
        callback = function(ev)
          require("dotfiles.org").hold_smear(ev.match == "OrgPresentEnter")
        end,
      })
    end,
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
      return {
        width = require("config.settings").org.present_width,
        margin = require("config.settings").org.present_margin,
        title_font = require("config.settings").org.present_title_font,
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
          require("dotfiles.org").run_block()
        end,
        ft = "org",
        desc = "Run code block",
      },
      {
        "<localleader>be",
        function()
          require("dotfiles.snip").run_selection()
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
      require("dotfiles.snip").setup()
    end,
  },
}
