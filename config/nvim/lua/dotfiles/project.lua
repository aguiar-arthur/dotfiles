local M = {}

local MARKERS = {
  "Makefile",
  "package.json",
  "Cargo.toml",
  "deps.edn",
  "project.clj",
  "bb.edn",
  "pyproject.toml",
  "pytest.ini",
  ".nvim.lua",
  ".git",
}

local asked = {}
local running

local function read(path)
  local ok, lines = pcall(vim.fn.readfile, path)
  return ok and table.concat(lines, "\n") or nil
end

function M.root()
  return vim.fs.root(0, { MARKERS }) or vim.fn.getcwd()
end

local guesses = {
  function(root)
    local make = read(root .. "/Makefile")
    if make then
      return ("\n" .. make):find("\ntest%s*:") and "make test" or "make"
    end
  end,
  function(root)
    local ok, package = pcall(vim.json.decode, read(root .. "/package.json") or "")
    if ok and vim.tbl_get(package, "scripts", "test") then
      return "npm test"
    end
  end,
  function(root)
    return read(root .. "/Cargo.toml") and "cargo test" or nil
  end,
  function(root)
    local test = (read(root .. "/deps.edn") or ""):match(":test%s*(%b{})")
    return test and test:find(":main-opts", 1, true) and "clojure -M:test" or nil
  end,
  function(root)
    return read(root .. "/project.clj") and "lein test" or nil
  end,
  function(root)
    return (read(root .. "/bb.edn") or ""):find("[%s{]test%s*{") and "bb test" or nil
  end,
  function(root)
    if read(root .. "/pyproject.toml") or read(root .. "/pytest.ini") then
      return vim.fn.shellescape(require("dotfiles.lang.python").path(root)) .. " -m pytest"
    end
  end,
}

function M.guess(root)
  for _, guess in ipairs(guesses) do
    local command = guess(root)
    if command then
      return command
    end
  end
end

local function known(root)
  return asked[root] or vim.g.project_command or M.guess(root)
end

local function list(root, command, output)
  local lines = vim.split((output:gsub("\27%[[%d;]*%a", "")), "\n", { trimempty = true })
  table.insert(lines, 1, ("Entering directory '%s'"):format(root))
  vim.fn.setqflist({}, " ", {
    title = command,
    lines = lines,
    efm = "%DEntering directory '%f',%\\s%#--> %f:%l:%c," .. vim.go.errorformat,
  })
  -- why: on the added line, so ]q goes to the first error and not past it
  vim.fn.setqflist({}, "a", { idx = 1 })
end

local function finished(root, command, result)
  local stopped = running and running.stopped
  running = nil
  if stopped then
    vim.notify("Stopped: " .. command)
    return
  end
  list(root, command, result.stdout or "")
  if result.code == 0 then
    vim.cmd.cclose()
    vim.notify("Passed: " .. command)
    return
  end
  vim.notify(("Failed (exit %d): %s"):format(result.code, command), vim.log.levels.ERROR)
  local from = vim.api.nvim_get_current_win()
  vim.cmd("botright copen")
  vim.api.nvim_set_current_win(from)
end

function M.start(root, command)
  vim.cmd("silent! wall")
  vim.notify("Running: " .. command)
  -- why: its own process group, so stopping it also stops what it started
  local process = vim.system(
    { "sh", "-c", "(" .. command .. ") 2>&1" },
    { cwd = root, text = true, detach = true },
    vim.schedule_wrap(function(result)
      finished(root, command, result)
    end)
  )
  running = { command = command, pid = process.pid }
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = vim.api.nvim_create_augroup("user_project_command", { clear = true }),
    callback = function()
      if running then
        vim.uv.kill(-running.pid, "sigterm")
      end
    end,
  })
end

function M.stop()
  if not running then
    vim.notify("No project command is running", vim.log.levels.WARN)
    return
  end
  running.stopped = true
  vim.uv.kill(-running.pid, "sigterm")
end

local function busy()
  if running then
    vim.notify(
      ("Already running: %s (Space m q stops it)"):format(running.command),
      vim.log.levels.WARN
    )
  end
  return running ~= nil
end

function M.ask()
  if busy() then
    return
  end
  local root = M.root()
  vim.ui.input({
    prompt = "Command for " .. vim.fn.fnamemodify(root, ":~") .. ": ",
    default = known(root) or "",
  }, function(command)
    if command and vim.trim(command) ~= "" then
      asked[root] = command
      M.start(root, command)
    end
  end)
end

function M.run()
  if busy() then
    return
  end
  local root = M.root()
  local command = known(root)
  if command then
    M.start(root, command)
  else
    M.ask()
  end
end

return M
