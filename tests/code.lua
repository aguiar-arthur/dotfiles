local T = dofile(vim.env.DOT .. "/tests/lib.lua")

local python = require("dotfiles.lang.python")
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

T.case("clojure-lsp", function()
  local clojure_lsp = dofile(vim.fn.stdpath("config") .. "/after/lsp/clojure_lsp.lua")
  local clojure = T.dir({ ["deps.edn"] = {}, ["src/a.clj"] = { "(ns a)" } })
  local function clojure_root(file)
    local root = "not started"
    vim.cmd("noautocmd edit " .. file)
    clojure_lsp.root_dir(vim.api.nvim_get_current_buf(), function(dir)
      root = dir
    end)
    return root
  end
  T.eq(
    "clojure-lsp: a Clojure file gets its project root",
    vim.uv.fs_realpath(clojure_root(clojure .. "/src/a.clj")),
    vim.uv.fs_realpath(clojure)
  )
  T.eq(
    "clojure-lsp: a file outside any project starts without a root",
    clojure_root(T.dir({ ["c.clj"] = {} }) .. "/c.clj"),
    nil
  )
  T.eq("clojure-lsp: Conjure's log buffers start no server", {
    clojure_root(clojure .. "/conjure-log-123.cljc"),
    clojure_root(clojure .. "/conjure-log-dev.cljc"),
  }, { "not started", "not started" })

  local function range(line, from, to)
    return { start = { line = line, character = from }, ["end"] = { line = line, character = to } }
  end
  local function clojure_calls(method, calls)
    local client = {
      request = function(_, _, _, handler)
        handler(nil, calls, {})
      end,
    }
    clojure_lsp.on_init(client)
    local got
    client:request(method, {}, function(_, result)
      got = result
    end)
    return got[1]
  end
  local outgoing = clojure_calls("callHierarchy/outgoingCalls", {
    {
      fromRanges = {},
      to = {
        uri = "zipfile:///c.jar::clojure/string.clj",
        range = range(206, 14, 24),
        selectionRange = range(4, 3, 17),
      },
    },
  })
  local incoming = clojure_calls("callHierarchy/incomingCalls", {
    {
      fromRanges = {},
      from = { uri = "file:///a.clj", range = range(6, 6, 12), selectionRange = range(7, 3, 9) },
    },
  })
  T.eq("clojure-lsp: an outgoing call opens the callee, an incoming call its call site", {
    outgoing.to.selectionRange,
    outgoing.fromRanges,
    incoming.from.selectionRange,
    incoming.fromRanges,
  }, { range(206, 14, 24), { range(4, 3, 17) }, range(6, 6, 12), { range(7, 3, 9) } })
  local spec = {
    fromRanges = { range(1, 0, 3) },
    to = { range = range(9, 0, 3), selectionRange = range(9, 0, 3) },
  }
  T.eq(
    "clojure-lsp: a reply that already follows the spec is kept",
    clojure_calls("callHierarchy/outgoingCalls", { vim.deepcopy(spec) }),
    spec
  )
end)

T.case("Clojure jack-in", function()
  local jack_in = require("dotfiles.lang.clojure")
  local function repl(files)
    local cmd = jack_in.repl_command(T.dir(files))
    return cmd and cmd[1]
  end
  T.eq("clojure: deps.edn starts clojure", repl({ ["deps.edn"] = {}, ["bb.edn"] = {} }), "clojure")
  T.eq("clojure: project.clj starts lein", repl({ ["project.clj"] = {}, ["bb.edn"] = {} }), "lein")
  T.eq(
    "clojure: bb.edn alone starts Babashka on a free port",
    jack_in.repl_command(T.dir({ ["bb.edn"] = {} })),
    { "bb", "nrepl-server", "0" }
  )
  T.eq("clojure: no project file, no command", repl({}), nil)
  local function main_opts(deps)
    return jack_in.repl_command(T.dir({ ["deps.edn"] = deps }))[4]
  end
  local command = jack_in.repl_command(T.dir({ ["deps.edn"] = {} }))
  T.eq("clojure: the REPL's main is in its own alias, the last one", {
    #command,
    command[3]:find(":cider/nrepl {:extra-deps", 1, true) ~= nil,
    command[3]:find(':main-opts ["-m" "nrepl.cmdline"', 1, true) ~= nil,
    command[4],
  }, { 4, true, true, "-M:cider/nrepl" })
  T.eq(
    "clojure: deps.edn's :dev and :test aliases join the REPL",
    main_opts({
      '{:paths ["src"]',
      ' :aliases {:test {:extra-paths ["test"]}',
      "           :build {:deps {}}",
      '           :dev {:extra-paths ["dev"]}}}',
    }),
    "-M:dev:test:cider/nrepl"
  )
  T.eq(
    "clojure: a :dev outside :aliases is no alias",
    main_opts({ '{:deps {foo/bar {:mvn/version "1" :dev {}}}}' }),
    "-M:cider/nrepl"
  )
  T.stub(vim.g, "clojure_aliases", ":cljs")
  T.eq(
    "clojure: vim.g.clojure_aliases replaces them",
    main_opts({ "{:aliases {:dev {}}}" }),
    "-M:cljs:cider/nrepl"
  )
end)

T.case("Clojure: the project of a file", function()
  local clojure = require("dotfiles.lang.clojure")
  local root = T.dir({ ["deps.edn"] = {}, ["mod/project.clj"] = {}, ["mod/src/a.clj"] = {} })
  T.eq(
    "clojure: a module's REPL is its own, not the root's",
    clojure.root(root .. "/mod/src/a.clj"),
    vim.fs.normalize(root .. "/mod")
  )
end)

T.case("the project's command", function()
  local project = require("dotfiles.project")
  local function guess(files)
    return project.guess(T.dir(files))
  end
  T.eq("project: make test when the Makefile has it", {
    guess({ Makefile = { "all:", "test:", "\techo" } }),
    guess({ Makefile = { "all:", "\techo" } }),
  }, { "make test", "make" })
  T.eq("project: npm, cargo, lein and Babashka", {
    guess({ ["package.json"] = { '{"scripts":{"test":"x"}}' } }),
    guess({ ["Cargo.toml"] = {} }),
    guess({ ["project.clj"] = {} }),
    guess({ ["bb.edn"] = { "{:tasks {test {:task 1}}}" } }),
  }, { "npm test", "cargo test", "lein test", "bb test" })
  T.eq("project: clojure only with a :test alias that runs tests", {
    guess({ ["deps.edn"] = { '{:aliases {:test {:main-opts ["-m" "r"]}}}' } }),
    guess({ ["deps.edn"] = { '{:aliases {:test {:extra-paths ["test"]}}}' } }),
  }, { "clojure -M:test", nil })
  T.eq(
    "project: pytest for a Python project",
    vim.endswith(guess({ ["pyproject.toml"] = {} }), " -m pytest"),
    true
  )
  T.eq("project: nothing to guess", guess({ ["a.txt"] = {} }), nil)

  local dir = vim.fn.resolve(T.dir({ ["a.lua"] = { "1", "2" }, ["src/b.rs"] = { "1", "2", "3" } }))
  local told = {}
  T.stub(vim, "notify", function(msg)
    told[#told + 1] = msg
  end)
  local function wait_for(pattern)
    return vim.wait(5000, function()
      return vim.iter(told):any(function(msg)
        return msg:find(pattern, 1, true) ~= nil
      end)
    end)
  end
  local function entries()
    return vim.tbl_map(
      function(item)
        return { vim.api.nvim_buf_get_name(item.bufnr), item.lnum, item.col }
      end,
      vim.tbl_filter(function(item)
        return item.valid == 1 and item.lnum > 0
      end, vim.fn.getqflist())
    )
  end
  local windows = #vim.api.nvim_list_wins()
  local from = vim.api.nvim_get_current_win()
  project.start(dir, [[echo 'a.lua:2: boom'; echo '  --> src/b.rs:3:1' >&2; exit 3]])
  wait_for("Failed (exit 3)")
  T.eq("project: errors of stdout and stderr, found from the project's folder", entries(), {
    { dir .. "/a.lua", 2, 0 },
    { dir .. "/src/b.rs", 3, 1 },
  })
  T.eq("project: ]q starts at the first error", vim.fn.getqflist({ idx = 0 }).idx, 1)
  T.eq(
    "project: a failure opens the list and leaves the cursor",
    { #vim.api.nvim_list_wins(), vim.api.nvim_get_current_win() },
    { windows + 1, from }
  )
  project.start(dir, "true")
  wait_for("Passed: true")
  T.eq("project: a pass closes it", #vim.api.nvim_list_wins(), windows)

  project.start(dir, "sleep 20 & echo $! > child; wait")
  vim.wait(5000, function()
    return vim.uv.fs_stat(dir .. "/child") ~= nil and #vim.fn.readfile(dir .. "/child") > 0
  end)
  local child = tonumber(vim.fn.readfile(dir .. "/child")[1])
  told = {}
  project.run()
  T.eq("project: one at a time", told[1]:match("^Already running") ~= nil, true)
  project.stop()
  wait_for("Stopped:")
  T.eq(
    "project: stopping it stops what it started",
    vim.wait(3000, function()
      return vim.uv.kill(child, 0) ~= 0
    end),
    true
  )
  told = {}
  project.stop()
  T.eq("project: nothing left to stop", told, { "No project command is running" })
end)

T.case("Clojure: test failures beside the code", function()
  local tests = require("dotfiles.lang.clojure_tests")
  local root = vim.fn.resolve(T.dir({
    ["test/demo/core_test.clj"] = {
      "(ns demo.core-test)",
      "(deftest adds",
      " 1",
      " 2",
      " 3",
      " 4",
      " 5",
      " 6",
      " 7",
    },
    ["test/other/core_test.clj"] = { "(ns other.core-test)" },
  }))
  local log = {
    "; run-ns-tests: demo.core-test",
    "; ",
    "; Testing demo.core-test",
    "; ",
    "; FAIL in (adds) (core_test.clj:6)",
    "; sums",
    "; expected: (= 3 (+ 1 1))",
    ";   actual: (not (= 3 2))",
    "; -  3",
    "; +  2",
    "; ",
    "; ERROR in (boom) (Numbers.java:190)",
    "; expected: (= 1 (/ 1 0))",
    ";   actual: java.lang.ArithmeticException: Divide by zero",
    ";  at clojure.lang.Numbers.divide (Numbers.java:190)",
    ";     demo.core_test$fn__9177.invokeStatic (core_test.clj:9)",
    ";     clojure.test$test_var$fn__9896.invoke (test.clj:717)",
    "; ",
    "; Ran 3 tests containing 3 assertions.",
    "; 1 failures, 1 errors.",
    "{:test 3, :fail 1}",
  }
  local function shown()
    local found = vim.tbl_map(
      function(each)
        local name = vim.api.nvim_buf_get_name(each.bufnr):sub(#root + 2)
        return { name, each.lnum + 1, each.message }
      end,
      vim.diagnostic.get(nil, { namespace = vim.api.nvim_get_namespaces().dotfiles_clojure_tests })
    )
    table.sort(found, function(a, b)
      return a[2] < b[2]
    end)
    return found
  end
  tests.show(log, root)
  local fail = {
    "test/demo/core_test.clj",
    6,
    "sums\nexpected: (= 3 (+ 1 1))\nactual: (not (= 3 2))",
  }
  local boom = {
    "test/demo/core_test.clj",
    9,
    "expected: (= 1 (/ 1 0))\nactual: java.lang.ArithmeticException: Divide by zero",
  }
  T.eq(
    "clojure tests: a failure on its line, an error on the project's line",
    shown(),
    { fail, boom }
  )
  vim.list_extend(log, { "; run-current-test: adds", "; ", "nil" })
  tests.show(log, root)
  T.eq("clojure tests: one test passing clears only its own", shown(), { boom })
  tests.show({ "; eval (root-form): 1", "1" }, root)
  T.eq("clojure tests: a log with no test run keeps them", shown(), { boom })
  tests.show({ "; run-all-tests", "; Ran 3 tests containing 3 assertions." }, root)
  T.eq("clojure tests: a run that passes clears them all", shown(), {})
end)

T.case("LSP progress", function()
  require("dotfiles.progress").setup()
  local shown = {}
  vim.api.nvim_create_autocmd("Progress", {
    callback = function(ev)
      if ev.data.id == "dotfiles.lsp.-1.index" then
        shown[#shown + 1] = { ev.data.title, ev.data.status, ev.data.percent }
      end
    end,
  })
  local function lsp_progress(value)
    vim.api.nvim_exec_autocmds("LspProgress", {
      group = "user_lsp_progress",
      pattern = value.kind,
      data = { client_id = -1, params = { token = "index", value = value } },
    })
  end
  lsp_progress({ kind = "begin", title = "Indexing" })
  lsp_progress({ kind = "report", title = "Indexing", percentage = 40 })
  lsp_progress({ kind = "end", title = "Indexing" })
  T.eq("progress: a server's task becomes one native progress message", shown, {
    { "LSP: Indexing", "running", 0 },
    { "LSP: Indexing", "running", 40 },
    { "LSP: Indexing", "success", 100 },
  })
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

T.case("Clojure: waiting for the REPL", function()
  local clojure = require("dotfiles.lang.clojure")
  T.stub(clojure, "poll", 10)
  T.stub(clojure, "limit", 200)
  local connected, told, jobs = 0, {}, {}
  T.stub(package.loaded, "conjure.client.clojure.nrepl.action", {
    ["connect-port-file"] = function()
      connected = connected + 1
    end,
  })
  T.stub(vim, "notify", function(msg, level)
    told[#told + 1] = { msg, level }
  end)
  local function terminal(running)
    local buf = vim.api.nvim_create_buf(false, true)
    if running then
      local job = vim.fn.jobstart({ "sleep", "5" })
      jobs[#jobs + 1] = job
      vim.b[buf].terminal_job_id = job
    end
    return buf
  end
  local dir = T.dir()

  clojure.connect_when_ready(dir .. "/.nrepl-port", terminal(true))
  vim.fn.writefile({ "1234" }, dir .. "/.nrepl-port")
  vim.wait(1000, function()
    return connected > 0
  end, 10)
  T.eq("clojure: a port file connects Conjure", { connected, #told }, { 1, 0 })

  clojure.connect_when_ready(dir .. "/never", terminal(false))
  vim.wait(1000, function()
    return #told > 0
  end, 10)
  T.eq(
    "clojure: a REPL that exits before it is ready says so",
    told[1],
    { "The REPL stopped before it was ready", vim.log.levels.ERROR }
  )

  clojure.connect_when_ready(dir .. "/never", terminal(true))
  vim.wait(1000, function()
    return #told > 1
  end, 10)
  T.eq(
    "clojure: a REPL that never writes its port gives up",
    { told[2] and told[2][1]:match("^The REPL did not start within") ~= nil, connected },
    { true, 1 }
  )
  for _, job in ipairs(jobs) do
    vim.fn.jobstop(job)
  end
end)

T.case("Clojure: stopping a REPL that is still starting", function()
  local clojure = require("dotfiles.lang.clojure")
  T.stub(clojure, "poll", 10)
  local told = {}
  T.stub(vim, "notify", function(msg)
    told[#told + 1] = msg
  end)
  local buf = vim.api.nvim_create_buf(false, true)
  local job = vim.fn.jobstart({ "sleep", "5" })
  vim.b[buf].terminal_job_id = job
  T.stub(Snacks.terminal, "get", function() end)
  T.stub(Snacks.terminal, "open", function()
    return {
      buf = buf,
      buf_valid = function()
        return true
      end,
    }
  end)
  T.stub(require("dotfiles.buffers"), "close_terminal", function()
    vim.fn.jobstop(job)
  end)
  vim.cmd("edit " .. T.dir({ ["bb.edn"] = { "{}" } }) .. "/bb.edn")
  clojure.jack_in()
  clojure.stop_repl()
  vim.wait(200)
  T.eq("clojure: it stops quietly, with nothing about a REPL that died", told, { "REPL stopped" })
end)

T.case("Clojure: two ticks queued at once", function()
  local clojure = require("dotfiles.lang.clojure")
  T.stub(clojure, "poll", 10)
  local connected, errors = 0, {}
  T.stub(package.loaded, "conjure.client.clojure.nrepl.action", {
    ["connect-port-file"] = function()
      connected = connected + 1
    end,
  })
  T.stub(vim, "schedule_wrap", function(fn)
    return function(...)
      local args = { ... }
      for _ = 1, 2 do
        vim.schedule(function()
          local ok, err = pcall(fn, unpack(args))
          if not ok then
            errors[#errors + 1] = tostring(err)
          end
        end)
      end
    end
  end)
  local port = T.dir() .. "/.nrepl-port"
  vim.fn.writefile({ "1234" }, port)
  local buf = vim.api.nvim_create_buf(false, true)
  local job = vim.fn.jobstart({ "sleep", "5" })
  vim.b[buf].terminal_job_id = job
  clojure.connect_when_ready(port, buf)
  vim.wait(500, function()
    return connected > 0
  end, 10)
  vim.wait(100)
  vim.fn.jobstop(job)
  T.eq(
    "clojure: the second tick sees the closed timer: one connect, no error",
    { connected, errors },
    { 1, {} }
  )
end)

T.done()
