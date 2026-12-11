test_lua() {
  printf 'local x = 1\nreturn x\n' >"$PROJ/sample.lua"
  if ! mason lua-language-server; then
    skip "lua_ls attaches to Lua" "not installed by Mason"
    return
  fi
  start_nvim "$PROJ" sample.lua
  probe "lua_ls attaches to Lua" "$(clients lua_ls)" 1 60
  probe "Space l c / l C and grr / gri / grt are mapped for the server" '(vim.fn.maparg("<leader>lc", "n") ~= "" and vim.fn.maparg("<leader>lC", "n") ~= "" and vim.fn.maparg("grr", "n", false, true).buffer == 1 and vim.fn.maparg("gri", "n", false, true).buffer == 1 and vim.fn.maparg("grt", "n", false, true).buffer == 1) and 1 or 0' 1 10
  lua_do 'vim.g.lsp_id = vim.lsp.get_clients({ name = "lua_ls" })[1].id'
  keys Space l R
  probe "Space l R restarts lua_ls" 'P.lua_ls_restarted()' 1 60
  stop_nvim
}

term_has() {
  echo "P.terminal_has(\"$1\")"
}

terminal_windows() {
  echo '#vim.tbl_filter(function(w) return vim.bo[vim.api.nvim_win_get_buf(w)].buftype == "terminal" end, vim.api.nvim_list_wins())'
}

run_case() {
  local label="$1" tool="$2" file="$3" marker="$4"
  if ! have "$tool"; then
    skip "$label: ,r runs the file" "$tool not installed"
    return
  fi
  start_nvim "$PROJ/run" "$file"
  keys ,r
  probe "$label: ,r runs the file" "$(term_has "$marker")" 1 30
  stop_nvim
}

test_run() {
  mkdir -p "$PROJ/run"
  printf 'print("RUN_OK_python")\n' >"$PROJ/run/hello.py"
  printf 'print("RUN_OK_lua")\n' >"$PROJ/run/hello.lua"
  printf 'echo RUN_OK_sh\n' >"$PROJ/run/hello.sh"
  printf 'echo RUN_OK_zsh\n' >"$PROJ/run/hello.zsh"
  run_case Python python3 hello.py RUN_OK_python
  run_case Lua nvim hello.lua RUN_OK_lua
  run_case Shell bash hello.sh RUN_OK_sh
  run_case Zsh zsh hello.zsh RUN_OK_zsh
  start_nvim "$PROJ/run" hello.py
  keys ,r
  probe "Python: first run opens one terminal window" "$(terminal_windows)" 1 20
  keys ,r
  sleep 2
  probe "Python: running again reuses the window" "$(terminal_windows)" 1 10
  stop_nvim
  mkdir -p "$PROJ/run/sub"
  [ -x "$PROJ/run/.venv/bin/python" ] || python3 -m venv "$PROJ/run/.venv"
  printf 'import os, sys\nprint("VENV", sys.prefix.endswith(".venv"), os.path.basename(os.getcwd()))\n' >"$PROJ/run/sub/where.py"
  start_nvim "$PROJ/run" sub/where.py
  send ":call append('$', 'print(\"SAVED_OK\")')<CR>"
  keys ,r
  probe "Python: ,r uses the .venv from the file's folder" "$(term_has "VENV True sub")" 1 30
  probe "Python: ,r saves the file first" "$(term_has SAVED_OK)" 1 10
  stop_nvim
}

test_debug() {
  mkdir -p "$PROJ/run"
  printf 'x = 1\ny = x + 1\nprint(y)\n' >"$PROJ/run/dbg.py"
  start_nvim "$PROJ/run" dbg.py
  menu_shows "Python: the , menu lists the debug group" "debug"
  keys :2 Enter
  keys ,db
  probe "Python: ,db sets a breakpoint" 'vim.tbl_count(require("dap.breakpoints").get())' 1 20
  keys ,dc
  probe "Python: ,dc stops at the breakpoint" 'require("dap").session() and require("dap").session().stopped_thread_id and 1 or 0' 1 60
  probe "Python: the debug panels and the program's terminal open" 'P.dap_panels()' 2 10
  probe "Python: the cursor stays in the code" 'vim.bo.filetype' python 5
  keys ,de
  probe "Python: ,de shows the value under the cursor" 'P.hovers()' 1 10
  keys Escape
  lua_do 'P.close_hovers()'
  keys :2 Enter 0 w w v '$' ,de
  probe "Python: ,de in visual mode evaluates the selection" 'require("dap-view.state").hover' 'x + 1' 10
  lua_do 'P.close_hovers()'
  keys Escape
  keys :2 Enter 0 w w
  keys ,dw
  probe "Python: ,dw watches the expression under the cursor" 'vim.tbl_count(require("dap-view.state").watched_expressions)' 1 10
  keys :3 Enter
  keys ,dC
  probe "Python: ,dC runs to the cursor" 'P.dap_line()' 3 30
  keys ,dt
  probe "Python: ,dt ends the session" 'require("dap").session() and 1 or 0' 0 20
  keys ,du
  probe "Python: ,du closes the panels" 'P.dap_panels()' 0 10
  stop_nvim
}

test_servers_per_language() {
  mkdir -p "$PROJ/servers"
  printf 'x = 1\n' >"$PROJ/servers/a.py"
  printf 'x=1\n' >"$PROJ/servers/a.sh"
  printf '<p>x</p>\n' >"$PROJ/servers/a.html"
  printf 'a { color: red; }\n' >"$PROJ/servers/a.css"
  printf '{}\n' >"$PROJ/servers/a.json"
  printf 'a: 1\n' >"$PROJ/servers/a.yaml"
  printf 'a = 1\n' >"$PROJ/servers/a.toml"
  printf '\\documentclass{article}\n' >"$PROJ/servers/a.tex"
  printf '@article{a, title={x}}\n' >"$PROJ/servers/a.bib"
  printf '# A\n' >"$PROJ/servers/a.md"
  printf 'const x: number = 1;\n' >"$PROJ/servers/a.ts"
  printf 'const y = 1;\n' >"$PROJ/servers/a.js"
  printf 'int main(void) { return 0; }\n' >"$PROJ/servers/a.c"
  printf 'class A {}\n' >"$PROJ/servers/A.java"
  mkdir -p "$PROJ/servers/src"
  printf '[package]\nname = "a"\nversion = "0.1.0"\nedition = "2021"\n' >"$PROJ/servers/Cargo.toml"
  printf 'fn main() {}\n' >"$PROJ/servers/src/main.rs"
  local item file server
  for item in a.py:basedpyright:basedpyright a.py:ruff:ruff a.sh:bashls:bash-language-server \
    a.html:html:vscode-html-language-server a.css:cssls:vscode-css-language-server \
    a.json:jsonls:vscode-json-language-server a.yaml:yamlls:yaml-language-server \
    a.toml:taplo:taplo a.tex:texlab:texlab a.bib:texlab:texlab a.md:marksman:marksman \
    a.ts:ts_ls:typescript-language-server a.js:ts_ls:typescript-language-server \
    a.c:clangd:clangd src/main.rs:rust_analyzer:rust-analyzer A.java:jdtls:; do
    file="${item%%:*}"
    server="${item#*:}"
    if { [ -n "${server#*:}" ] && ! mason "${server#*:}"; } || { [ -z "${server#*:}" ] && ! have "${server%%:*}"; }; then
      skip "${server%%:*} attaches to $file" "not installed"
      continue
    fi
    start_nvim "$PROJ/servers" "$file"
    probe "${server%%:*} attaches to $file" "$(clients "${server%%:*}")" 1 120
    stop_nvim
  done
}

test_language_actions() {
  mkdir -p "$PROJ/lang"
  printf 'import sys\nimport os\n\nprint(os.name, sys.argv)\n' >"$PROJ/lang/imp.py"
  printf 'vim.g.test_sourced = 1\n' >"$PROJ/lang/src.lua"
  if mason ruff; then
    start_nvim "$PROJ/lang" imp.py
    probe "ruff attaches to Python" "$(clients ruff)" 1 60
    # why: a server just attached may not answer yet, and the key then does nothing
    for _ in 1 2 3; do
      keys ,o
      wait_for 'vim.fn.getline(1)' 'import os' 6 && break
    done
    probe "Python: ,o sorts the imports" 'vim.fn.getline(1)' 'import os' 5
    stop_nvim
  else
    skip "Python: ,o sorts the imports" "ruff not installed by Mason"
  fi
  start_nvim "$PROJ/lang" src.lua
  keys ,s
  probe "Lua: ,s sources the file" 'vim.g.test_sourced or 0' 1 10
  stop_nvim
}

format_case() {
  local name="$1" file="$2" server="$3" want="$4" base="$PROJ/format"
  start_nvim "$base" "$file"
  if [ -n "$server" ]; then
    probe "$name: $server attaches" "$(clients "$server")" 1 60
  fi
  keys Space s
  probe "$name" "vim.fn.join(vim.fn.readfile(\"$file\"), \"|\")" "$want" 20
  stop_nvim
}

test_format() {
  local base="$PROJ/format" free="$PROJ/format-free" trust="$XDG_STATE_HOME/nvim/trust"
  rm -rf "$base" "$free"
  mkdir -p "$base" "$free"
  printf 'local  a   =   {1,2}\n' >"$free/a.lua"
  : >"$base/stylua.toml"
  : >"$base/ruff.toml"
  : >"$base/.rumdl.toml"
  : >"$base/taplo.toml"
  printf '{}\n' >"$base/cljfmt.edn"
  printf '{}\n' >"$base/deps.edn"
  printf '[*.sh]\nindent_style = space\nindent_size = 2\n' >"$base/.editorconfig"
  printf '{}\n' >"$base/.prettierrc"
  printf 'local  a   =   {1,2}\n' >"$base/a.lua"
  printf 'x  =  [1,2]\n' >"$base/a.py"
  printf 'if true; then\necho   hi\nfi\n' >"$base/a.sh"
  printf '# A\n\n\n\ntext\n' >"$base/a.md"
  printf 'a=1\n' >"$base/a.toml"
  printf '{"a":1,"b":[1,2]}\n' >"$base/a.json"
  printf '(defn f [x]\n(inc x))\n' >"$base/a.clj"
  if have stylua; then
    format_case "save formats Lua with stylua" a.lua "" "local a = { 1, 2 }"
    start_nvim "$free" a.lua
    keys gg A ' -- x' Escape Space s
    probe "save leaves a file without a style marker as typed" 'vim.fn.readfile("a.lua")[1]' "local  a   =   {1,2} -- x" 10
    stop_nvim
  else
    skip "save formats Lua with stylua" "stylua not installed"
  fi
  if mason ruff; then
    format_case "save formats Python with ruff" a.py "" "x = [1, 2]"
  else
    skip "save formats Python with ruff" "ruff not installed by Mason"
  fi
  if have shfmt; then
    format_case "save formats shell with shfmt" a.sh "" "if true; then|  echo hi|fi"
  else
    skip "save formats shell with shfmt" "shfmt not installed"
  fi
  if have rumdl; then
    format_case "save formats Markdown with rumdl" a.md "" "# A||text"
  else
    skip "save formats Markdown with rumdl" "rumdl not installed"
  fi
  if mason taplo; then
    format_case "save formats TOML with taplo" a.toml taplo "a = 1"
  else
    skip "save formats TOML with taplo" "taplo not installed by Mason"
  fi
  if have clojure-lsp; then
    format_case "save formats Clojure with cljfmt" a.clj clojure_lsp "(defn f [x]|  (inc x))"
  else
    skip "save formats Clojure with cljfmt" "clojure-lsp not installed"
  fi
  if have prettier; then
    : >"$base/.nvim.lua"
    mkdir -p "$(dirname "$trust")"
    printf '%s %s\n' "$(shasum -a 256 "$base/.nvim.lua" | cut -d' ' -f1)" "$(cd "$base" && pwd -P)/.nvim.lua" >>"$trust"
    format_case "save formats JSON with a trusted project's prettier" a.json "" '{ "a": 1, "b": [1, 2] }'
  else
    skip "save formats JSON with a trusted project's prettier" "prettier not installed"
  fi
}

test_lsp_use() {
  local base="$PROJ/lsp"
  rm -rf "$base"
  mkdir -p "$base"
  printf 'def greet(name):\n    return name\n\n\ngreet("x")\n' >"$base/a.py"
  printf 'import os\n' >"$base/b.py"
  printf 'local function helper() end\n\nhelper()\n' >"$base/a.lua"
  if mason basedpyright-langserver; then
    start_nvim "$base" a.py
    probe "LSP: basedpyright attaches" "$(clients basedpyright)" 1 60
    sleep 3
    keys 5G 0 gd
    probe "Python: gd goes to the definition" 'vim.fn.line(".")' 1 20
    keys gg 0 w Space l n
    wait_for 'vim.bo.filetype' snacks_input 10
    keys C-u welcome Enter
    probe "Python: Space l n renames the definition and its call" 'vim.fn.getline(1) .. " " .. vim.fn.getline(5)' 'def welcome(name): welcome("x")' 20
    keys G o welc
    probe "Python: completion offers what the server knows" 'vim.iter(require("blink.cmp.completion.list").items):any(function(i) return i.source_id == "lsp" and i.label == "welcome" end) and 1 or 0' 1 20
    keys Escape
    stop_nvim
  else
    skip "Python: gd, rename and completion" "basedpyright not installed by Mason"
  fi
  if mason ruff; then
    start_nvim "$base" b.py
    probe "LSP: ruff attaches" "$(clients ruff)" 1 60
    probe "LSP: and reports the unused import" '#vim.diagnostic.get(0) > 0 and 1 or 0' 1 30
    keys gg w Space l a
    wait_for 'vim.bo.filetype' snacks_picker_input 15
    keys Remove
    sleep 1
    keys Enter
    probe "Python: Space l a applies a code action" 'vim.fn.getline(1)' "" 20
    stop_nvim
  else
    skip "Python: Space l a applies a code action" "ruff not installed by Mason"
  fi
  if mason lua-language-server; then
    start_nvim "$base" a.lua
    probe "LSP: lua_ls attaches for a jump" "$(clients lua_ls)" 1 60
    sleep 3
    keys 3G 0 gd
    probe "Lua: gd goes to the definition" 'vim.fn.line(".")' 1 20
    stop_nvim
  else
    skip "Lua: gd goes to the definition" "lua_ls not installed by Mason"
  fi
}

test_project_command() {
  local base="$PROJ/project"
  rm -rf "$base"
  mkdir -p "$base/src"
  printf 'test:\n\t@echo "src/a.lua:2: boom"; exit 1\n' >"$base/Makefile"
  printf 'local a\nlocal b\n' >"$base/src/a.lua"
  start_nvim "$base/src" a.lua
  keys Space m m
  probe "Space m m runs the project's tests and lists the error" 'vim.iter(vim.fn.getqflist()):any(function(i) return i.lnum == 2 and vim.endswith(vim.api.nvim_buf_get_name(i.bufnr), "src/a.lua") end) and 1 or 0' 1 20
  probe "and the cursor stays in the code" 'vim.bo.filetype' lua 5
  keys ']q'
  probe "and ]q jumps to the error" 'vim.fn.line(".")' 2 5
  stop_nvim
}

neotest_count() {
  echo "P.test_count(\"$1\")"
}

test_test_keys() {
  local base="$PROJ/tests"
  mkdir -p "$base/py"
  printf 'def test_ok():\n    assert 1 + 1 == 2\n\n\ndef test_bad():\n    value = 1\n    assert value == 2\n' >"$base/py/test_ok.py"
  local stopped='require("dap").session() and require("dap").session().stopped_thread_id and 1 or 0'
  start_nvim "$base/py" test_ok.py
  menu_shows "Python: the , menu lists the tests group" "tests"
  if [ ! -x "$base/py/.venv/bin/python" ]; then
    python3 -m venv "$base/py/.venv" >/dev/null 2>&1
    perl -e 'alarm 120; exec @ARGV' "$base/py/.venv/bin/pip" install -q pytest >/dev/null 2>&1
  fi
  if "$base/py/.venv/bin/python" -c "import pytest" 2>/dev/null; then
    keys 2G ,tt
    probe "Python: ,tt runs the test under the cursor" "$(neotest_count passed)" 1 60
    probe "and only that one" "$(neotest_count failed)" 0 5
    keys ,tf
    probe "Python: ,tf passes the file through Neotest" "$(neotest_count failed)" 1 60
    keys gg ']T'
    probe "Python: ]T jumps to the failed test" 'vim.fn.line(".")' 5 15
    if mason debugpy-adapter; then
      keys 7G ,db ,td
      probe "Python: ,td debugs the test under the cursor" "$stopped" 1 60
      keys ,dt
    else
      skip "Python: ,td debugs the test under the cursor" "debugpy not installed by Mason"
    fi
  else
    skip "Python: ,tf passes the file through Neotest" "pytest could not be installed"
  fi
  stop_nvim
}

clojure_eval() {
  send ':lua require("conjure.client.clojure.nrepl.debugger").state["last-request"] = nil<CR>'
  send ":call setline(line(\"\$\") + 1, \"$1\")<CR>"
  keys G
  keys ,er
}

clojure_debug_keys() {
  local request='(require("conjure.client.clojure.nrepl.debugger").state["last-request"] or {})'
  local value="${request}[\"debug-value\"]" coor="table.concat($request.coor or {}, \".\")"
  local logged='vim.iter(vim.api.nvim_list_bufs()):any(function(b) return vim.api.nvim_buf_get_name(b):find("conjure-log", 1, true) and table.concat(vim.api.nvim_buf_get_lines(b, 0, -1, false), " "):find("%s", 1, true) end) and 1 or 0'
  local nested='#dbg (identity (+ (inc 0) (inc 1)))' broken='(let [a 7] #break (inc a))'

  clojure_eval "$nested"
  probe "Clojure: a #dbg form stops at its first value" "$value" 1 30
  keys ,do
  probe "Clojure: ,do goes to the next value" "$value" 2 15
  keys ,dc
  clojure_eval "$nested"
  probe "Clojure: and stops again" "$value" 1 30
  keys ,dO
  probe "Clojure: ,dO goes to the value of the form around it" "$value" 3 15
  keys ,dc
  clojure_eval "$nested"
  probe "Clojure: and stops once more" "$value" 1 30
  keys ,dt
  probe "Clojure: ,dt ends the evaluation" 'vim.fn.getreg("c")' QUIT 15

  clojure_eval "$broken"
  probe "Clojure: a #break stops there" "$value" 8 30
  keys ,dl
  probe "Clojure: ,dl shows the locals" "$(printf "$logged" "a = 7")" 1 15
  keys ,dv
  probe "Clojure: ,dv inspects the value" "$(printf "$logged" "TYPE = long")" 1 15
  keys ,dc

  clojure_eval '(defn g [y] (* y 10))'
  # why: ,di reads the called function's source from the file
  send ':silent write<CR>'
  clojure_eval '#dbg (inc (g (+ 1 2)))'
  probe "Clojure: stopped before a call" "$value" 3 30
  keys ,di
  probe "Clojure: ,di goes into the function called" "$coor" 3.1 15
  keys ,dt
  probe "Clojure: and the debugger is left" 'vim.fn.getreg("c")' QUIT 15
}

test_clojure() {
  mkdir -p "$PROJ/clj"
  printf '(ns demo)\n(defn f [x] x)\n' >"$PROJ/clj/demo.clj"
  start_nvim "$PROJ/clj" demo.clj
  probe "Clojure: Conjure keeps ,rr for refresh" 'vim.fn.maparg(",rr", "n", false, true).desc or ""' "Refresh changed namespaces" 30
  probe "Clojure: Conjure keeps ,tc for the test under the cursor" 'vim.fn.maparg(",tc", "n", false, true).desc or ""' "Run the test under the cursor" 10
  menu_shows "Clojure: the , menu lists the evaluate group" "evaluate"
  probe "Clojure: ,r does not run a file" 'vim.fn.maparg(",r", "n") == "" and 1 or 0' 1 5
  if have clojure-lsp; then
    probe "Clojure: clojure-lsp attaches" "$(clients clojure_lsp)" 1 60
    probe "Clojure: ,o stays paredit's raise" 'vim.fn.maparg(",o", "n", false, true).desc or ""' "Raise form"
  fi
  keys ,cj
  probe "Clojure: ,cj without deps.edn says so" 'Snacks.notifier.get_history()[#Snacks.notifier.get_history()].msg' "No deps.edn, project.clj or bb.edn above this file"
  stop_nvim
  printf '{:paths ["."] :aliases {:test {:main-opts ["-m" "no.such.runner"]}}}\n' >"$PROJ/clj/deps.edn"
  if ! have clojure; then
    skip "Clojure: ,cj starts the REPL and connects" "clojure not installed"
    return
  fi
  echo 1 >"$PROJ/clj/.nrepl-port"
  start_nvim "$PROJ/clj" demo.clj
  if have clojure-lsp; then
    probe "Clojure: a project starts clojure-lsp" "$(clients clojure_lsp)" 1 60
  fi
  keys ,cj
  probe "Clojure: ,cj replaces a dead .nrepl-port" '(vim.fn.readfile(".nrepl-port")[1] or "1") ~= "1" and 1 or 0' 1 240
  probe "Clojure: ,cj connects Conjure" 'require("conjure.client.clojure.nrepl.state").get("conn") and 1 or 0' 1 30
  probe "Clojure: completion asks the REPL (Conjure's omnifunc in blink)" '(vim.bo.omnifunc == "v:lua._conjure_omnifunc" and require("blink.cmp.config").sources.providers.omni.enabled()) and 1 or 0' 1 10
  local terminals='#vim.tbl_filter(function(w) return vim.bo[vim.api.nvim_win_get_buf(w)].buftype == "terminal" end, vim.api.nvim_list_wins())'
  keys ,ct
  probe "Clojure: ,ct hides the REPL window and the cursor stays" "($terminals) .. vim.bo.filetype" 0clojure 10
  keys ,ct
  probe "Clojure: ,ct shows it again" "($terminals) .. vim.bo.filetype" 1clojure 10
  keys ,dd
  keys G o
  keys "(let [a 1] #break (inc a))" Escape
  keys ,er
  probe "Clojure: ,dd and a #break stop in the debugger" 'require("conjure.client.clojure.nrepl.debugger").state["last-request"] and 1 or 0' 1 30
  keys ,dc
  probe "Clojure: ,dc lets it run on to its result" 'vim.fn.getreg("c")' 2 30
  clojure_debug_keys
  local failures='table.concat(vim.tbl_map(function(d) return d.lnum + 1 end, vim.diagnostic.get(0, { namespace = vim.api.nvim_get_namespaces().dotfiles_clojure_tests })), " ")'
  printf '(ns demo-test (:require [clojure.test :refer [deftest is]]))\n(deftest adds\n  (is (= 3 (+ 1 1))))\n' >"$PROJ/clj/demo_test.clj"
  send ':silent edit demo_test.clj<CR>'
  keys ,eb
  sleep 2
  keys ,tn
  probe "Clojure: a failing test is marked on its line" "$failures" 3 30
  send ':silent! %s/(= 3 /(= 2 /<CR>'
  send ':silent write<CR>'
  keys ,eb
  sleep 2
  keys ,tn
  probe "Clojure: and the mark goes when it passes" "$failures" "" 30
  send ':silent edit demo.clj<CR>'
  keys ,cq
  probe "Clojure: ,cq stops the REPL" "($terminals) .. vim.fn.filereadable(\".nrepl-port\")" 00 15
  sleep 2
  probe "Clojure: and reports no failed terminal" "$(notified "Terminal exited")" 0 5
  stop_nvim
  rm -f "$PROJ/clj/deps.edn" "$PROJ/clj/.nrepl-port"
  if ! have bb; then
    skip "Clojure: ,cj starts Babashka for bb.edn" "bb not installed"
    return
  fi
  printf '{}\n' >"$PROJ/clj/bb.edn"
  start_nvim "$PROJ/clj" demo.clj
  keys ,cj
  probe "Clojure: ,cj starts Babashka for bb.edn and connects" 'require("conjure.client.clojure.nrepl.state").get("conn") and 1 or 0' 1 60
  stop_nvim
  rm -f "$PROJ/clj/bb.edn" "$PROJ/clj/.nrepl-port"
}
