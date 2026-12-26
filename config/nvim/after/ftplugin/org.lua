require("dotfiles.org").name_keys()

if vim.bo.buftype ~= "" then
  return
end

local ok, mp = pcall(require, "mini.pairs")
if ok then
  mp.map_buf(
    0,
    "i",
    "$",
    { action = "closeopen", pair = "$$", neigh_pattern = "[^\\$].", register = { cr = false } }
  )
end
