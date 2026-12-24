local T = dofile(vim.env.DOT .. "/tests/lib.lua")

T.case("mason", function()
  local mason = require("dotfiles.install.mason")
  local settings =
    { mason_tools = { "shellcheck" }, mason_servers = { lua_ls = "lua-language-server" } }
  T.eq(
    "mason: servers give their package names",
    mason.wanted(settings),
    { "lua-language-server", "shellcheck" }
  )
  T.stub(package.loaded, "mason-registry", {
    get_installed_package_names = function()
      return { "shellcheck" }
    end,
  })
  local packages = T.dir({
    ["shellcheck/venv/bin/activate"] = {},
    ["ruff/venv/bin/python"] = {},
    ["taplo/bin/taplo"] = {},
  })
  vim.fn.setfperm(packages .. "/ruff/venv/bin/python", "rwxr-xr-x")
  T.eq(
    "mason: lists what is not installed",
    mason.missing(settings, T.dir()),
    { "lua-language-server" }
  )
  T.eq("mason: a venv without its Python is broken", mason.broken(packages), { shellcheck = true })
  T.eq(
    "mason: a broken package counts as missing, so install reinstalls it",
    mason.missing(settings, packages),
    { "lua-language-server", "shellcheck" }
  )
  local function pkg(installed, latest)
    return {
      is_installed = function()
        return installed ~= nil
      end,
      get_installed_version = function()
        return installed
      end,
      get_latest_version = function()
        return latest or error("offline")
      end,
    }
  end
  local packages_by_name = {
    old = pkg("1.0", "1.1"),
    current = pkg("2.0", "2.0"),
    absent = pkg(nil, "3.0"),
    offline = pkg("1.0", nil),
  }
  local registry = {
    get_package = function(name)
      return packages_by_name[name] or error("not in the registry")
    end,
  }
  T.eq(
    "mason: an update reinstalls only what has a newer version",
    mason.outdated({ "old", "current", "absent", "offline", "unknown" }, registry),
    { "old" }
  )
end)

T.case("a step that crashes", function()
  local ran, quit = {}, nil
  for _, step in ipairs({ "mason", "parsers", "org", "spell" }) do
    T.stub(require("dotfiles.install." .. step), "install", function(_, _, _, update)
      ran[#ran + 1] = step .. (update and "+" or "")
      if step == "parsers" then
        error("boom")
      end
    end)
  end
  T.stub(vim, "cmd", function(command)
    quit = command
  end)
  T.stub(io, "stdout", { write = function() end })
  require("dotfiles.install").run(true)
  T.eq(
    "install: the steps after a crash still run, and an update reaches each",
    ran,
    { "mason+", "parsers+", "org+", "spell+" }
  )
  T.eq("install: a crash ends Neovim with an error", quit, "cquit 1")
end)

T.case("spell files", function()
  local spell_files = require("dotfiles.install.spell").files
  local spell = T.dir()
  local files = spell_files({ "en_us", "pt_br" }, spell)
  T.eq("spell: only non-English files are fetched", #files, 1)
  T.eq(
    "spell: pt_br comes from the Vim mirror",
    files[1] and files[1].url:match("pt%.utf%-8%.spl$") ~= nil,
    true
  )
  vim.fn.writefile({}, spell .. "/pt.utf-8.spl")
  T.eq("spell: a file already there is skipped", spell_files({ "pt_br" }, spell), {})
end)

T.case("installing parsers", function()
  local ran = {}
  local function step(name)
    return function()
      ran[#ran + 1] = name
      return { wait = function() end }
    end
  end
  T.stub(package.loaded, "nvim-treesitter", {
    install = step("install"),
    update = step("update"),
    get_installed = function()
      return { "lua" }
    end,
  })
  T.stub(vim.fn, "executable", function()
    return 1
  end)
  local failures = {}
  require("dotfiles.install.parsers").install({ parsers = { "lua" } }, failures, function() end)
  T.eq(
    "parsers: an install also updates old parsers to the restored queries",
    { ran, failures },
    { { "install", "update" }, {} }
  )
end)

T.case("treesitter parsers", function()
  local treesitter = require("dotfiles.treesitter")
  T.stub(package.loaded, "nvim-treesitter", {
    get_installed = function()
      return { "lua", "bash" }
    end,
  })
  T.eq("treesitter: lists the parsers not installed", treesitter.missing({ "lua", "rust", "go" }), {
    "rust",
    "go",
  })
  T.eq("treesitter: none when all are there", treesitter.missing({ "bash" }), {})
end)

T.done()
