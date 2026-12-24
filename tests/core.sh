test_look() {
  start_nvim "$PROJ" look.lua
  lua_do 'vim.api.nvim_echo({ { "look" } }, false, { id = "look", kind = "progress", source = "test", status = "running", percent = 40 })'
  probe "the statusline shows running progress" 'MiniStatusline.active():find(vim.trim(vim.ui.progress_status()), 1, true) and vim.ui.progress_status() ~= "" and 1 or 0' 1 10
  lua_do 'vim.api.nvim_echo({ { "look" } }, false, { id = "look", kind = "progress", source = "test", status = "success", percent = 100 })'
  stop_nvim
}

test_windows() {
  printf 'return 1\n' >"$PROJ/look.lua"
  start_nvim "$PROJ" look.lua
  keys :e Space sample.lua Enter
  wait_for 'vim.fn.expand("%:t")' sample.lua 10
  keys C-w v
  keys Space b d
  probe "Space b d keeps both windows" "$(tiles)" 2 5
  probe "Space b d shows the other buffer" 'vim.fn.expand("%:t")' look.lua 5
  keys C-w o
  keys Space b d
  probe "Space b d on the last buffer shows the dashboard" 'vim.bo.filetype' snacks_dashboard 10
  probe "in the window the file had, not a float" 'vim.api.nvim_win_get_config(0).relative' "" 5
  stop_nvim
  start_nvim "$PROJ" look.lua
  keys Space o p
  wait_for '#Snacks.picker.get({ source = "explorer" })' 1 10
  keys C-l
  wait_for 'vim.bo.filetype' lua 5
  keys : q Enter
  local tries=20
  while [ "$tries" -gt 0 ] && "${TMUX[@]}" has-session 2>/dev/null; do
    sleep 0.5
    tries=$((tries - 1))
  done
  if "${TMUX[@]}" has-session 2>/dev/null; then
    fail ":q on the last file quits beside the file tree" "Neovim is still open"
  else
    pass ":q on the last file quits beside the file tree"
  fi
}
