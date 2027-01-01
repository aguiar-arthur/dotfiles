test_lua() {
  printf 'local x = 1\nreturn x\n' >"$PROJ/sample.lua"
  if ! mason lua-language-server; then
    skip "lua_ls attaches to Lua" "not installed by Mason"
    return
  fi
  start_nvim "$PROJ" sample.lua
  probe "lua_ls attaches to Lua" "$(clients lua_ls)" 1 60
  stop_nvim
}

term_has() {
  echo "P.terminal_has(\"$1\")"
}

test_run() {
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
  keys :2 Enter
  keys ,db
  keys ,dc
  probe "Python: ,dc stops at a ,db breakpoint with the project's Python" 'require("dap").session() and require("dap").session().stopped_thread_id and 1 or 0' 1 60
  keys :2 Enter 0 w w v '$' ,de
  probe "Python: ,de in visual mode evaluates the selection" 'require("dap-view.state").hover' 'x + 1' 10
  lua_do 'P.close_hovers()'
  keys Escape
  keys ,dt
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
  mkdir -p "$PROJ/servers/src"
  printf '[package]\nname = "a"\nversion = "0.1.0"\nedition = "2021"\n' >"$PROJ/servers/Cargo.toml"
  printf 'fn main() {}\n' >"$PROJ/servers/src/main.rs"
  local item file server
  for item in a.py:basedpyright:basedpyright a.py:ruff:ruff a.sh:bashls:bash-language-server \
    a.html:html:vscode-html-language-server a.css:cssls:vscode-css-language-server \
    a.json:jsonls:vscode-json-language-server a.yaml:yamlls:yaml-language-server \
    a.toml:taplo:taplo a.tex:texlab:texlab a.bib:texlab:texlab a.md:marksman:marksman \
    a.ts:ts_ls:typescript-language-server a.js:ts_ls:typescript-language-server \
    a.c:clangd:clangd src/main.rs:rust_analyzer:rust-analyzer; do
    file="${item%%:*}"
    server="${item#*:}"
    if ! mason "${server#*:}"; then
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
  if mason ruff; then
    start_nvim "$PROJ/lang" imp.py
    probe "ruff attaches to Python" "$(clients ruff)" 1 60
    keys ,o
    probe "Python: ,o sorts the imports" 'vim.fn.getline(1)' 'import os' 20
    stop_nvim
  else
    skip "Python: ,o sorts the imports" "ruff not installed by Mason"
  fi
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
  printf '[*.sh]\nindent_style = space\nindent_size = 2\n' >"$base/.editorconfig"
  printf '{}\n' >"$base/.prettierrc"
  printf 'local  a   =   {1,2}\n' >"$base/a.lua"
  printf 'x  =  [1,2]\n' >"$base/a.py"
  printf 'if true; then\necho   hi\nfi\n' >"$base/a.sh"
  printf '# A\n\n\n\ntext\n' >"$base/a.md"
  printf 'a=1\n' >"$base/a.toml"
  printf '{"a":1,"b":[1,2]}\n' >"$base/a.json"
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
  if have prettier; then
    : >"$base/.nvim.lua"
    mkdir -p "$(dirname "$trust")"
    printf '%s %s\n' "$(shasum -a 256 "$base/.nvim.lua" | cut -d' ' -f1)" "$(cd "$base" && pwd -P)/.nvim.lua" >>"$trust"
    format_case "save formats JSON with a trusted project's prettier" a.json "" '{ "a": 1, "b": [1, 2] }'
  else
    skip "save formats JSON with a trusted project's prettier" "prettier not installed"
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
  start_nvim "$base/py" test_ok.py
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
  else
    skip "Python: ,tf passes the file through Neotest" "pytest could not be installed"
  fi
  stop_nvim
}
