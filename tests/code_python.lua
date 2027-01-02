local T = dofile(vim.env.DOT .. "/tests/lib.lua")

local python = require("dotfiles.python")
local root = T.dir({ ["src/a.py"] = {}, [".venv/bin/python"] = { "#!/bin/sh" } })
vim.fn.setfperm(root .. "/.venv/bin/python", "rwxr-xr-x")

T.case("python path", function()
  vim.cmd("edit " .. root .. "/src/a.py")
  T.stub(vim.env, "VIRTUAL_ENV", "/elsewhere")
  T.eq("python: an activated $VIRTUAL_ENV comes first", python.path(), "/elsewhere/bin/python")
  vim.env.VIRTUAL_ENV = nil
  T.eq("python: then the project's .venv", python.path(), root .. "/.venv/bin/python")
  local plain = T.dir({ ["src/a.py"] = {}, ["venv/bin/python"] = { "#!/bin/sh" } })
  vim.fn.setfperm(plain .. "/venv/bin/python", "rwxr-xr-x")
  T.eq("python: or its venv", python.path(plain .. "/src"), plain .. "/venv/bin/python")
  local empty = T.dir({ ["src/a.py"] = {}, ["venv/README"] = {} })
  T.eq(
    "python: a venv folder with no interpreter is not one",
    python.path(empty .. "/src"),
    vim.fn.exepath("python3")
  )
  vim.cmd("edit " .. T.dir({ ["b.py"] = {} }) .. "/b.py")
  T.eq("python: then python3", python.path(), vim.fn.exepath("python3"))
  T.stub(vim.env, "PATH", "/nonexistent")
  T.eq(
    "python: without python3 on PATH, the bare name (never an empty command)",
    python.path(),
    "python3"
  )
end)

T.case("debugpy", function()
  require("lazy").load({ plugins = { "nvim-dap" } })
  local adapter = require("dap").adapters.python
  local bin = T.dir({ ["debugpy-adapter"] = { "#!/bin/sh" } })
  vim.fn.setfperm(bin .. "/debugpy-adapter", "rwxr-xr-x")
  local got, told
  T.stub(vim, "notify", function(msg, level)
    told = { msg, level }
  end)
  T.stub(vim.env, "PATH", bin)
  adapter(function(found)
    got = found
  end)
  T.eq(
    "debugpy: the adapter is looked up when a session starts",
    got,
    { type = "executable", command = bin .. "/debugpy-adapter" }
  )
  got = nil
  vim.env.PATH = T.dir()
  adapter(function(found)
    got = found
  end)
  T.eq(
    "debugpy: without it no session starts, and the message says how to install it",
    { got == nil, told },
    { true, { "debugpy is not installed: :MasonInstall debugpy", vim.log.levels.ERROR } }
  )
end)

T.case(",r and the debugger", function()
  T.stub(vim.env, "VIRTUAL_ENV", nil)
  vim.cmd("edit " .. root .. "/src/a.py")
  local runner = T.config("plugins/run.lua")[1].opts
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "x = 1" })
  runner.before_run_filetype()
  T.eq("python: ,r saves the file first", vim.fn.readfile(root .. "/src/a.py"), { "x = 1" })
  T.eq(
    "python: ,r runs with the project's venv",
    runner.filetype.python()[2],
    vim.fn.shellescape(root .. "/.venv/bin/python")
  )
  local dap = { adapters = {}, configurations = {} }
  T.stub(package.loaded, "dap", dap)
  T.stub(package.loaded, "dap-view", { setup = function() end })
  require("dotfiles.debug").setup()
  T.eq(
    "python: the debugger runs the program with the project's venv",
    dap.configurations.python[1].pythonPath(),
    root .. "/.venv/bin/python"
  )
end)

T.case("python in every tool", function()
  vim.cmd("enew")
  T.eq(
    "python: a folder can be given, whatever the buffer",
    python.path(root .. "/src"),
    root .. "/.venv/bin/python"
  )
  local basedpyright = dofile(vim.fn.stdpath("config") .. "/after/lsp/basedpyright.lua")
  local config = { root_dir = root, settings = vim.deepcopy(basedpyright.settings) }
  local kept_by_client = config.settings
  basedpyright.before_init({}, config)
  T.eq(
    "python: basedpyright gets the interpreter in the settings table its client already holds",
    { kept_by_client.python.pythonPath, kept_by_client.basedpyright ~= nil },
    { root .. "/.venv/bin/python", true }
  )
  config = { root_dir = root, settings = { python = { pythonPath = "/conda/bin/python" } } }
  basedpyright.before_init({}, config)
  T.eq(
    "python: a pythonPath set for the project or machine wins",
    config.settings.python.pythonPath,
    "/conda/bin/python"
  )
  require("lazy").load({ plugins = { "nvim-lspconfig" } })
  local function root_of(files, file)
    local dir = T.dir(files)
    vim.cmd("edit " .. dir .. "/" .. file)
    local got
    basedpyright.root_dir(vim.api.nvim_get_current_buf(), function(found)
      got = found
    end)
    return got and vim.uv.fs_realpath(got), vim.uv.fs_realpath(dir)
  end
  local got, dir = root_of({ ["pyproject.toml"] = {}, ["pkg/m.py"] = {} }, "pkg/m.py")
  T.eq("python: basedpyright's root is the project's", got, dir)
  got, dir = root_of({ ["lone/m.py"] = {} }, "lone/m.py")
  T.eq(
    "python: a lone file's folder is its root, never the folder of another buffer",
    got,
    dir and dir .. "/lone"
  )
  local adapter
  T.stub(package.loaded, "neotest-python", function(opts)
    adapter = opts
    return {}
  end)
  T.stub(package.loaded, "neotest", {
    setup = function() end,
  })
  local spec = vim.iter(T.config("plugins/test.lua")):find(function(item)
    return item[1] == "nvim-neotest/neotest"
  end)
  spec.config()
  T.eq(
    "python: neotest-python keeps its own lookup (venv/, Poetry, Pipenv, uv)",
    adapter.python,
    nil
  )
end)

T.done()
