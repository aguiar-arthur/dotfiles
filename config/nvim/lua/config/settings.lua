local M = {
  colorscheme = "dracula",
  wrap = true,
  format_on_save = true,
  spelllang = { "en_us", "pt_br" },
  org = {
    dir = "~/org",
    present_width = 140,
    present_margin = 2,
    present_title_font = "~/Library/Fonts/JetBrainsMonoNerdFont-Bold.ttf",
    present_math_scale = 1.5,
  },
  math = {
    font_size = "Large",
  },
  mason_servers = {
    "lua_ls",
    "basedpyright",
    "ruff",
    "bashls",
    "texlab",
    "jsonls",
    "yamlls",
    "taplo",
    "html",
    "cssls",
    "marksman",
    "ts_ls",
    "clangd",
    "rust_analyzer",
  },
  treesitter_indent = {
    "bash",
    "css",
    "html",
    "json",
    "lua",
    "toml",
  },
  mason_tools = { "shellcheck", "debugpy" },
  system_servers = { rumdl = "rumdl", clojure_lsp = "clojure-lsp", jdtls = "jdtls" },
  parsers = {
    "bash",
    "bibtex",
    "c",
    "clojure",
    "cpp",
    "css",
    "diff",
    "html",
    "java",
    "javascript",
    "json",
    "latex",
    "lua",
    "luadoc",
    "markdown",
    "markdown_inline",
    "python",
    "query",
    "regex",
    "ruby",
    "rust",
    "toml",
    "tsx",
    "typescript",
    "vim",
    "vimdoc",
    "yaml",
  },
}

local path = vim.fn.stdpath("config") .. "/lua/config/local.lua"
if vim.uv.fs_stat(path) then
  local ok, overrides = pcall(dofile, path)
  if not ok then
    vim.schedule(function()
      vim.notify("lua/config/local.lua failed: " .. tostring(overrides), vim.log.levels.ERROR)
    end)
  elseif type(overrides) == "table" then
    M = vim.tbl_deep_extend("force", M, overrides)
  end
end

return M
