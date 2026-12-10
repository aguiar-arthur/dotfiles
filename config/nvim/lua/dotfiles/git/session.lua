local M = {}

local function lifecycle()
  return require("codediff.ui.lifecycle")
end

local function snapshot(tab)
  return require("codediff").get_session(tab)
end

local function explorer(tab)
  local panel = lifecycle().get_panel(tab)
  return panel and panel.name == "explorer" and panel.view and panel or nil
end

function M.files(tab)
  local panel = explorer(tab)
  if not panel then
    return {}
  end
  local tree, files = panel.view.tree, {}
  local function walk(ids)
    for _, id in ipairs(ids) do
      local node = tree:get_node(id)
      if node and node.data and not node.data.type then
        files[#files + 1] = node.data
      elseif node then
        walk(node:get_child_ids() or {})
      end
    end
  end
  walk(vim.tbl_map(function(node)
    return node:get_id()
  end, tree:get_nodes()))
  return files
end

function M.current(tab)
  local panel = explorer(tab)
  return panel and panel.data.current_selection
end

function M.select(tab, file)
  local panel = explorer(tab)
  if not panel then
    return
  end
  local view = panel.view
  if vim.api.nvim_win_is_valid(view.winid or -1) then
    for line = 1, vim.api.nvim_buf_line_count(view.bufnr) do
      local node = view.tree:get_node(line)
      if node and node.data and node.data.path == file.path and node.data.group == file.group then
        vim.api.nvim_win_set_cursor(view.winid, { line, 0 })
        break
      end
    end
  end
  require("codediff").select_file(file.path, { group = file.group, tabpage = tab })
end

function M.revisions(tab)
  local panel = explorer(tab)
  return panel
    and {
      root = panel.data.git_root,
      base = panel.data.base_revision,
      target = panel.data.target_revision,
    }
end

function M.side(buf, tab)
  local session = snapshot(tab)
  if not session then
    return nil
  end
  local name = buf == session.original.bufnr and "original"
    or buf == session.modified.bufnr and "modified"
    or nil
  return name
    and { root = session.git_root, path = session[name].path, revision = session[name].revision }
end

function M.single(tab)
  local session = snapshot(tab)
  if not session then
    return nil
  end
  local original = (session.original.path or "") ~= ""
  local modified = (session.modified.path or "") ~= ""
  if original ~= modified then
    return original and "original" or "modified"
  end
end

function M.windows(tab)
  local session = snapshot(tab)
  if session then
    return session.original.winid, session.modified.winid
  end
end

function M.hunks(tab)
  local session = snapshot(tab)
  return session and session.changes or {}
end

function M.line(tab, from, to, lnum)
  return require("codediff.ui.view.compact").compute_corresponding_lnum(
    M.hunks(tab),
    from,
    to,
    lnum
  )
end

function M.redraw(tab)
  local panel = explorer(tab)
  if panel and vim.api.nvim_buf_is_valid(panel.view.bufnr or -1) then
    panel.view.tree:render()
  end
end

local base_ignore

function M.hide(tab, paths)
  local filter = require("codediff.config").options.explorer.file_filter
  base_ignore = base_ignore or vim.deepcopy(filter.ignore or {})
  filter.ignore = vim.list_extend(
    vim.deepcopy(base_ignore),
    vim.tbl_map(function(path)
      return "/" .. path
    end, paths)
  )
  local panel = explorer(tab)
  if panel and vim.api.nvim_buf_is_valid(panel.view.bufnr or -1) then
    require("codediff.ui.explorer.tree").rebuild(panel.view)
  end
end

function M.file_row(ctx)
  return require("codediff.ui.explorer.formatters").file(ctx)
end

function M.fetch_pr(number, root, options, callback)
  require("codediff.core.pull_request").fetch(number, root, options, callback)
end

return M
