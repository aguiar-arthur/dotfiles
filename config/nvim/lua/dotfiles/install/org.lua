local M = {}

function M.install(_, failures, say)
  require("lazy").load({ plugins = { "orgmode" } })
  local ok = vim.wait(300000, function()
    return vim.treesitter.language.add("org") == true
  end, 500)
  if ok then
    say("ok     org parser")
  else
    failures[#failures + 1] = "org parser not installed (:Org install_treesitter_grammar)"
  end
end

return M
