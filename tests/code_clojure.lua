local T = dofile(vim.env.DOT .. "/tests/lib.lua")

T.case("clojure-lsp", function()
  require("lazy").load({ plugins = { "nvim-lspconfig" } })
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
