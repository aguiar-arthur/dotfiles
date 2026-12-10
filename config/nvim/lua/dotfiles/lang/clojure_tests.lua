local M = {}

local namespace = vim.api.nvim_create_namespace("dotfiles_clojure_tests")

local RUNS = { "^; run%-ns%-tests:", "^; run%-all%-tests", "^; run%-current%-test:" }

local function header(line)
  return vim.iter(RUNS):any(function(pattern)
    return line:match(pattern) ~= nil
  end)
end

local function frame_of(line)
  local frame, file, row = line:match("^;%s+([%w_%.]+)[$/]%S* %(([%w_%-]+%.cljc?):(%d+)%)")
  if frame and not frame:match("^clojure%.") and not frame:match("^cider%.") then
    return { path = frame:gsub("%.", "/") .. file:match("%.%w+$"), line = tonumber(row) }
  end
end

local function finish(failure, found)
  if not failure then
    return
  end
  local message = vim.list_extend(failure.context, {
    "expected: " .. table.concat(failure.expected, " "),
    "actual: " .. table.concat(failure.actual, " "),
  })
  failure.message = table.concat(message, "\n")
  found[#found + 1] = failure
end

function M.parse(lines)
  local first
  for i = #lines, 1, -1 do
    if header(lines[i]) then
      first = i
      break
    end
  end
  if not first then
    return nil
  end
  local found, failure, part = {}, nil, nil
  for i = first + 1, #lines do
    local line = lines[i]
    local kind, name, file, row = line:match("^; (%u+) in %(([^)]*)%) %(([^:]+):(%d+)%)")
    if kind == "FAIL" or kind == "ERROR" then
      finish(failure, found)
      failure = { name = name, context = {}, expected = {}, actual = {} }
      part = "context"
      if kind == "FAIL" then
        failure.file, failure.line = file, tonumber(row)
      end
    elseif failure then
      local expected = line:match("^; expected: (.*)$")
      local actual = line:match("^;%s+actual: (.*)$")
      local frame = not failure.file and frame_of(line)
      if frame then
        failure.file, failure.line = frame.path, frame.line
      end
      if expected then
        part = "expected"
        failure.expected = { expected }
      elseif actual then
        part = "actual"
        failure.actual = { actual }
      elseif line:match("^; [%-%+] ") or line:match("^;%s+at ") or line == "; " then
        part = nil
      elseif line:match("^; Ran %d+ tests") or not line:match("^; ") then
        finish(failure, found)
        failure, part = nil, nil
      elseif part == "context" then
        failure.context[#failure.context + 1] = line:sub(3)
      elseif part then
        failure[part][#failure[part] + 1] = vim.trim(line:sub(3))
      end
    end
  end
  finish(failure, found)
  local only = lines[first]:match("^; run%-current%-test: (%S+)")
  return vim.tbl_filter(function(each)
    return each.file ~= nil
  end, found), only
end

local function resolve(root, file, name)
  local matches = vim.fs.find(function(base, dir)
    return base == vim.fs.basename(file) and vim.endswith(dir .. "/" .. base, "/" .. file)
  end, { path = root, type = "file", limit = 20 })
  for _, path in ipairs(matches) do
    local text = table.concat(vim.fn.readfile(path), "\n")
    if text:find("deftest[%s]+" .. vim.pesc(name) .. "%f[%s%)]") then
      return path
    end
  end
  return matches[1]
end

local function test_of(diagnostic)
  return diagnostic.user_data and diagnostic.user_data.test
end

function M.show(lines, root)
  local failures, only = M.parse(lines)
  if not failures then
    return
  end
  local by_buf = {}
  for _, diagnostic in ipairs(vim.diagnostic.get(nil, { namespace = namespace })) do
    by_buf[diagnostic.bufnr] = by_buf[diagnostic.bufnr] or {}
    if only and test_of(diagnostic) ~= only then
      table.insert(by_buf[diagnostic.bufnr], diagnostic)
    end
  end
  for _, failure in ipairs(failures) do
    local path = resolve(root, failure.file, failure.name)
    if path then
      local buf = vim.fn.bufadd(path)
      by_buf[buf] = by_buf[buf] or {}
      table.insert(by_buf[buf], {
        lnum = failure.line - 1,
        col = 0,
        message = failure.message,
        severity = vim.diagnostic.severity.ERROR,
        source = "clojure.test",
        user_data = { test = failure.name },
      })
    end
  end
  for buf, diagnostics in pairs(by_buf) do
    vim.diagnostic.set(namespace, buf, diagnostics)
  end
end

local function follow(log)
  local pending = false
  vim.api.nvim_buf_attach(log, false, {
    on_lines = function()
      if pending then
        return
      end
      pending = true
      -- why: Conjure writes a result in pieces, and on_lines runs under textlock
      vim.defer_fn(function()
        pending = false
        if vim.api.nvim_buf_is_valid(log) then
          local root = vim.fs.root(log, { { "deps.edn", "project.clj", "bb.edn" } })
          M.show(vim.api.nvim_buf_get_lines(log, 0, -1, false), root or vim.fn.getcwd())
        end
      end, 100)
    end,
  })
end

function M.watch()
  local followed = {}
  vim.api.nvim_create_autocmd({ "BufAdd", "BufNew", "BufWinEnter" }, {
    group = vim.api.nvim_create_augroup("user_clojure_tests", { clear = true }),
    pattern = "conjure-log-*",
    callback = function(ev)
      if not followed[ev.buf] then
        followed[ev.buf] = true
        vim.schedule(function()
          if vim.api.nvim_buf_is_valid(ev.buf) then
            follow(ev.buf)
          end
        end)
      end
    end,
  })
end

return M
