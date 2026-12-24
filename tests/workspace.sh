test_tree() {
  start_nvim "$PROJ" look.lua
  keys Space o p
  wait_for 'vim.bo.filetype' snacks_picker_list 15
  keys C-l
  probe "C-l goes from the file tree to the code" 'vim.bo.filetype' lua 5
  keys C-h
  probe "C-h goes back to the tree" 'vim.bo.filetype' snacks_picker_list 5
  stop_nvim
}
