local T = dofile(vim.env.DOT .. "/tests/lib.lua")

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
  local function splits()
    return #vim.tbl_filter(function(win)
      return vim.api.nvim_win_get_config(win).relative == ""
    end, vim.api.nvim_list_wins())
  end
  local windows = splits()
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
    { splits(), vim.api.nvim_get_current_win() },
    { windows + 1, from }
  )
  project.start(dir, "true")
  wait_for("Passed: true")
  T.eq("project: a pass closes it", splits(), windows)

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

T.done()
