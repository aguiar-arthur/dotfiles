test_org() {
  rm -rf "$T/org"
  mkdir -p "$T/org"
  printf '* TODO open me\n' >"$T/org/later.org"
  printf 'require("config.settings").org.dir = "%s"\n' "$T/org" >"$T/org.lua"
  start_nvim "$PROJ" start.txt
  send ":luafile $T/org.lua<CR>"
  keys Space n c
  sleep 1
  keys t
  probe "<leader>nc opens a capture in org" 'vim.bo.filetype' org 15
  probe "headlines keep Dracula's colors after orgmode loads" 'string.format("%06x", vim.api.nvim_get_hl(0, { name = "@org.headline.level1", link = false }).fg)' ff79c6
  keys 'capture test' Escape
  sleep 0.5
  keys C-c
  sleep 1
  keys y
  probe "C-c files it in inbox.org, created on the first capture" "(vim.fn.readfile(\"$T/org/inbox.org\")[1] or \"\")" '* TODO capture test' 15
  send ":edit $T/org/inbox.org<CR>"
  probe "the captured task opens" 'vim.fn.getline(1)' '* TODO capture test' 15
  keys g g c i t
  sleep 1
  keys d
  probe "cit then d marks it done in one go" 'vim.fn.getline(1)' '* DONE capture test' 15
  keys Space n d
  probe "<leader>nd opens the dashboard" 'vim.fn.search("Not planned$", "nw") > 0 and vim.bo.filetype' orgagenda 15
  probe "in a floating window" 'vim.api.nvim_win_get_config(0).relative' editor
  send ":call search('open me')<CR>"
  probe "the dashboard lists the task" 'vim.api.nvim_get_current_line():find("open me") and 1 or 0' 1 15
  keys Enter
  probe "Enter opens the item in the window under it" 'vim.api.nvim_win_get_config(0).relative == "" and vim.api.nvim_get_current_line()' '* TODO open me' 15
  keys Space n d
  sleep 1
  keys Escape
  probe "Esc closes the dashboard" 'vim.bo.filetype' org 15
  keys Space n y
  probe "<leader>ny opens the year calendar" 'vim.bo.filetype' orgyear 15
  keys f
  probe "f goes to the next year" "vim.fn.search([[^ $(($(date +%Y) + 1))]], [[nw]])" 1 15
  keys Escape
  probe "Esc closes it" 'vim.bo.filetype' org 15
  send ":edit $T/org/inbox.org<CR>"
  keys Space n s
  sleep 1
  keys 'calculus' Enter
  probe "<leader>ns asks the subject and opens a capture" 'vim.b.org_capture_window_id and 1 or 0' 1 15
  keys 'limits' Escape
  sleep 0.5
  keys C-c
  sleep 1
  keys y
  probe "the note is filed in its subject's file" "vim.fn.filereadable(\"$T/org/notes/calculus.org\")" 1 15
  keys Space n s
  sleep 1
  keys 'calc' Tab
  sleep 0.5
  keys Enter
  probe "Tab completes a subject that exists" 'vim.b.org_capture_window_id and 1 or 0' 1 15
  keys 'derivatives' Escape
  sleep 0.5
  keys C-c
  probe "and the note joins its file" "#vim.iter(vim.fn.readfile(\"$T/org/notes/calculus.org\")):filter(function(l) return vim.startswith(l, [[* ]]) end):totable()" 2 15
  send ":edit $T/org/notes/calculus.org<CR>"
  keys g g , l s
  probe ",ls gives a heading an ID to link to" 'require("dotfiles.org.links").id() and 1 or 0' 1 15
  printf '* target\n:PROPERTIES:\n:ID: abc-123\n:END:\n' >"$T/org/target.org"
  printf '* source\n[[id:abc-123][target]]\n' >"$T/org/source.org"
  send ":wall | edit $T/org/target.org<CR>"
  keys g g , l b
  probe ",lb lists the links to the heading" '#(Snacks.picker.get()[1] and Snacks.picker.get()[1]:items() or {})' 1 15
  keys Escape Escape
  stop_nvim
}

test_org_run() {
  printf '* Code\n#+begin_src bash\na=from\necho $a-sniprun\n#+end_src\n\n#+begin_src lua\nlocal n = vim.fn.has("nvim")\nprint(n .. "-from-neovim")\n#+end_src\n\n#+begin_src bash\nsleep 3; echo slept-$((1+1))\n#+end_src\n' >"$PROJ/run.org"
  local shown='vim.inspect(vim.tbl_map(function(m) return m[4].virt_lines end, vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })))'
  start_nvim "$PROJ" run.org
  probe "org files load orgmode" 'vim.bo.filetype' org 15
  keys g g ] k
  probe "]k goes to the next block" 'vim.fn.line(".")' 2
  keys ] k
  probe "and the next" 'vim.fn.line(".")' 7
  keys :3 Enter , b e
  probe ",be runs a block of several lines in a folded file, output below it" "$shown"':find("from%-sniprun") and 1 or 0' 1 20
  probe "and only that block" "$shown"':find("from%-neovim") and 1 or 0' 0 3
  probe "with a row of air above it" 'vim.iter(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })):any(function(m) local l = m[4].virt_lines return l ~= nil and l[1][1][1] == "" and l[2] ~= nil and l[2][1][1]:find("from%-sniprun") ~= nil end) and 1 or 0' 1
  keys :9 Enter , b e
  probe ",be runs a Lua block inside Neovim" "$shown"':find("1%-from%-neovim") and 1 or 0' 1 20
  keys , b c
  probe ",bc clears the results" "$shown"':find("from%-") and 1 or 0' 0 10
  keys :3 Enter , b w
  probe ",bw writes the output in the file" 'vim.fn.search("^: from-sniprun$", "nw")' 8 20
  keys u
  keys :13 Enter , b e
  probe "a block that takes a while says it is running" "$shown"':find("running") and 1 or 0' 1 3
  probe "and then shows what it printed" "$shown"':find("slept%-2") and not '"$shown"':find("running") and 1 or 0' 1 20
  keys :13 Enter , b e
  sleep 1
  keys , b c
  sleep 3
  probe ",bc stops a running block, whose output never shows" "$shown"':find("slept") and 1 or 0' 0 2
  keys :3 Enter V j , b e
  probe "a selection runs too, and sniprun works again after being stopped" "$shown"':find("from%-sniprun") and 1 or 0' 1 20
  stop_nvim
}
