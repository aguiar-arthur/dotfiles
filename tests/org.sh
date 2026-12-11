test_org() {
  rm -rf "$T/org"
  printf 'require("config.settings").org.dir = "%s"\n' "$T/org" >"$T/org.lua"
  start_nvim "$PROJ" start.txt
  send ":luafile $T/org.lua<CR>"
  keys Space n c
  sleep 1
  keys t
  probe "<leader>nc opens a capture in org" 'vim.bo.filetype' org 15
  probe "the org parser highlights it" 'vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()] and 1 or 0' 1
  probe "spelling is on in org" 'vim.wo.spell and 1 or 0' 1
  probe "headlines keep Dracula's colors after orgmode loads" 'string.format("%06x", vim.api.nvim_get_hl(0, { name = "@org.headline.level1", link = false }).fg)' ff79c6
  keys 'capture test' Escape
  sleep 0.5
  keys C-c
  sleep 1
  keys y
  probe "C-c files it in refile.org, created on the first capture" "(vim.fn.readfile(\"$T/org/refile.org\")[1] or \"\")" '* TODO capture test' 15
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

test_org_present() {
  printf '#+TITLE: Deck\n\n* First\n:NOTES:\nhello\n:END:\none\n#+PAUSE\ntwo\n#+begin_src bash\necho in-slide\n#+end_src\n\n* Second\n[[file:pic.png]]\n' >"$PROJ/deck.org"
  cp "$DOT/docs/img/screenshot.png" "$PROJ/pic.png"
  local count='vim.inspect(vim.api.nvim_win_get_config(0).footer or ""):match("%d+ / %d+")'
  local dots='vim.trim((vim.tbl_filter(function(c) return c[2] == "OrgPresentStep" end, vim.api.nvim_win_get_config(0).footer or {})[1] or { "" })[1])'
  local titled='#vim.tbl_filter(function(w) return vim.inspect(vim.api.nvim_win_get_config(w).title or ""):find("TITLE", 1, true) ~= nil end, vim.api.nvim_list_wins())'
  start_nvim "$PROJ" deck.org
  probe "org files load orgmode" 'vim.bo.filetype' org 15
  lua_do '_G.slides_seen = {} vim.api.nvim_create_autocmd("User", { pattern = "OrgPresent*", callback = function(ev) table.insert(_G.slides_seen, ev.match .. (ev.data.index or "")) end })'
  probe ":help org-present works in an Org file" 'vim.fn.getcompletion("org-present", "help")[1] or ""' org-present
  keys :3 Enter , p
  probe ",p presents from the slide under the cursor, counting the cover" "$count" '2 / 3'
  probe "the presentation hides the statusline" 'vim.o.laststatus' 0
  probe "it leaves a margin above the slide" 'vim.api.nvim_win_get_config(0).row' 2
  probe "and stops the cursor's smear, which would draw over the slide" 'tostring(require("smear_cursor").enabled)' false
  probe "the slide title's band keeps Dracula's pink over the plugin's default" 'string.format("%06x", vim.api.nvim_get_hl(0, { name = "OrgPresentTitle", link = false }).bg or 0)' ff79c6
  probe "the footer shows the time since it started" 'vim.inspect(vim.api.nvim_win_get_config(0).footer or ""):match("%d%d:%d%d") and 1 or 0' 1
  probe "a slide with #+PAUSE starts at its first step" "$dots" '●○'
  keys n
  probe "n shows the next step before the next slide" "($count) .. \" \" .. $dots" '2 / 3 ●●'
  keys /echo Enter , b e
  probe "a block run on a slide shows its output inside the panel" 'vim.inspect(vim.tbl_map(function(m) return m[4].virt_lines end, vim.api.nvim_buf_get_extmarks(0, vim.api.nvim_create_namespace("org_present"), 0, -1, { details = true }))):find("\"OrgPresentCode\" }, { \"in-slide\", \"OrgPresentOutput\"", 1, true) and 1 or 0' 1 20
  lua_do 'local row = vim.fn.search("in-slide", "n") vim.api.nvim_buf_set_extmark(0, vim.api.nvim_create_namespace("sniprun"), row - 1, 0, { virt_lines = { { { "other", "X" } } } })'
  probe "another plugin's output under a block is drawn into the panel" 'vim.inspect(vim.api.nvim_buf_get_extmarks(0, vim.api.nvim_create_namespace("sniprun"), 0, -1, { details = true })):find("\"OrgPresentCode\" }, { \"other\"", 1, true) and 1 or 0' 1
  keys n
  probe "then goes to the next slide" "$count" '3 / 3'
  probe "it tells others when it starts and changes slides" 'table.concat(_G.slides_seen, " ")' 'OrgPresentEnter2 OrgPresentSlide2 OrgPresentSlide3'
  probe "a picture the terminal cannot show is a label with its name" 'vim.inspect(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })):find("pic.png", 1, true) and 1 or 0' 1
  resize 100 40
  probe "a smaller terminal shrinks the slide" 'vim.api.nvim_win_get_width(0)' 96
  probe "and redraws its footer to fit" 'vim.fn.strdisplaywidth(table.concat(vim.tbl_map(function(c) return c[1] end, vim.api.nvim_win_get_config(0).footer)))' 94
  lua_do 'vim.api.nvim_buf_set_extmark(0, vim.api.nvim_create_namespace("probe"), 0, 0, {})'
  keys p
  probe "p goes back to the previous slide, all its steps shown" "($count) .. \" \" .. $dots" '2 / 3 ●●'
  probe "changing slides keeps other plugins' marks" '#vim.api.nvim_buf_get_extmarks(0, vim.api.nvim_create_namespace("probe"), 0, -1, {})' 1
  resize 100 13
  probe "a slide taller than the window says there is more below" 'vim.inspect(vim.api.nvim_win_get_config(0).footer or ""):find("↓", 1, true) and 1 or 0' 1
  resize 100 40
  keys N
  probe "N shows the slide's speaker notes" "${titled/TITLE/Notes} .. (vim.iter(vim.api.nvim_list_bufs()):any(function(b) return vim.api.nvim_buf_get_lines(b, 0, 1, false)[1] == \"hello\" end) and \" hello\" or \"\")" '1 hello'
  keys N
  probe "and hides them again" "${titled/TITLE/Notes}" 0
  keys 1 G
  probe "a count before G goes to that slide" "$count" '1 / 3'
  lua_do 'local b = vim.fn.bufnr("deck.org") vim.api.nvim_buf_set_lines(b, 13, 14, false, { "* Renamed" }) vim.api.nvim_buf_call(b, function() vim.cmd("silent write") end)'
  keys G
  probe "saving the file rebuilds the slides" 'vim.inspect(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })):find("Renamed", 1, true) and 1 or 0' 1
  keys ?
  probe "? lists the keys" "${titled/TITLE/Keys}" 1
  keys q
  probe "q closes the list and stays in the presentation" "${titled/TITLE/Keys} .. vim.o.laststatus" '00'
  keys q
  probe "q ends it and brings the statusline back" 'vim.o.laststatus' 3
  probe "and the cursor's smear" 'tostring(require("smear_cursor").enabled)' true
  probe "and tells others" '_G.slides_seen[#_G.slides_seen]' OrgPresentLeave3
  keys :OrgPresent Enter
  probe ":OrgPresent starts it too, at the slide under the cursor" "$count" '2 / 3'
  keys q
  stop_nvim
}
