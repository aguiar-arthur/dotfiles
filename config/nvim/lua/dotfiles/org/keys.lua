local M = {}

function M.name()
  local ok, wk = pcall(require, "which-key")
  if ok then
    wk.add({
      buffer = 0,
      { "<localleader>b", group = "code blocks" },
      { "<localleader>i", group = "insert / date" },
      { "<localleader>l", group = "links" },
      { "<localleader>m", group = "formulas" },
      { "<localleader>n", group = "note" },
      { "<localleader>x", group = "clock / effort" },
    })
  end
end

return M
