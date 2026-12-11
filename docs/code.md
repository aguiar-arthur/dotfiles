# Code

Language servers, formatting, the `,` keys that run, test and debug a file, and the project's
own command; Python and Clojure in detail. Its relationships are in [map](map.md).

## Language

- **Mason server**: a server in `settings.mason_servers`, installed by Mason and the only kind
  `mason-lspconfig` enables.
- **system server**: a server in `settings.system_servers` (rumdl, clojure-lsp, jdtls), enabled only
  when its binary is on `PATH`.
- **style marker**: a project file that declares a formatter's style (`stylua.toml`,
  `[tool.ruff]`, …); without one, nothing formats on save.
- **local leader keys**: `,` keys that exist only in the file types that have them.

## How it works

### Servers

`dotfiles/lsp.lua` sets them up when nvim-lspconfig loads.

- Mason installs `settings.mason_servers` and `settings.mason_tools` (shellcheck, debugpy); only
  those servers are enabled (`automatic_enable = mason_servers`). Nothing installs at startup:
  after adding one, run `macos/nvim/install.sh` (`dotfiles/install/` installs what is missing).
- rumdl, clojure-lsp and jdtls (`macos/nvim/Brewfile`) are enabled when their binary exists. stylua,
  shfmt and prettier also come from that Brewfile.
- blink.cmp, a dependency of nvim-lspconfig, adds its completion capabilities to every server.
- JavaScript, TypeScript, Java, C, C++ and Rust have a server and a parser, with no formatter
  marker, tests or debugger of ours; `<leader>lf` formats through the server. The `ruby` parser is
  for files `,r` runs.
- `LspAttach` (`lsp.attach`) maps `gd`, `grr` / `gri` / `grt` to Snacks pickers and the
  `<leader>l` menu (Neovim's `grn` / `gra` / `grx` stay). A picker key warns when no server on the
  buffer offers the method. It clears `formatexpr` (so `gq` wraps prose) and maps `,o` (organize
  imports) only when the server offers it and the file type has no `,o`.
- One Python: `dotfiles.lang.python` is what `,r`, the debugger and basedpyright
  (`python.pythonPath`, set in `before_init` unless the project or machine set one) use, so a
  `.venv` works without activating it. `before_init` changes `config.settings` in place (a new
  table never reaches the server). The root is lspconfig's markers or the file's folder.
  neotest-python keeps its own lookup (`venv/`, Poetry, Pipenv, uv). An active `$VIRTUAL_ENV`
  comes first in both.
- clojure-lsp's call hierarchy replies leave `fromRanges` empty; `after/lsp/clojure_lsp.lua`
  wraps the client's `request` and moves the call site into `fromRanges` and `range` into
  `selectionRange` when it is empty. Remove it (and its case in `tests/code_clojure.lua`) once
  `vim.lsp.buf.incoming_calls()` lists call sites without it.
- `zipPlugin` stays enabled: clojure-lsp jumps into `zipfile://<jar>::<path>` sources.
- Code lenses show for every server that sends them (`grx` runs one, `<leader>uC` hides them); a
  review keeps them and virtual lines off (see [git](git.md)).
- `dotfiles/progress.lua` turns `LspProgress` into native progress messages (`nvim_echo`,
  `kind = "progress"`, one id per client and token): the statusline shows
  `vim.ui.progress_status()`, ui2 shows the message, Ghostty draws its bar (OSC 9;4). A task with no
  percentage counts as 0% until it ends.
- `vim.lsp.linked_editing_range` is on (html renames the closing tag).
- Diagnostics: virtual lines on the cursor line, virtual text on the others, signs from
  `dotfiles/icons.lua`.
- Python: ruff uses UTF-16 positions like basedpyright and has hover off (`K` is
  basedpyright's); organize imports is ruff's.
- `*.json.*` files are JSON; prettier gets `--parser json` for them.

### Formatting

conform formats on save (stylua, ruff, shfmt, prettier, rumdl; taplo and clojure-lsp through the
LSP fallback), only in projects with that tool's style marker (`style_markers` in
`dotfiles/format.lua`: `stylua.toml`, `[tool.ruff]`, an `.editorconfig` section for the shell,
`.rumdl.toml`, `cljfmt.edn`, …). A bare `.editorconfig` or `pyproject.toml` does not count.
`<leader>lf` formats anywhere (LaTeX only this way). `<leader>uf` turns saving off everywhere,
`<leader>uF` in this buffer.

prettier (Homebrew's, never `node_modules/.bin`) runs only where a trusted, unchanged `.nvim.lua`
sits next to the prettier config; elsewhere `<leader>lf` falls back to the server. `trusted()`
reads Neovim's `trust` file (`stdpath("state")`, `<sha256> <path>` lines); if its format changes,
prettier stops and the trust cases of `tests/files.lua` fail.

### Run, test, debug

Each `,` key is in its plugin's spec with `ft`, so it exists only there and loads the plugin on
first use; a missing tool says so.

- `,r` (code_runner.nvim) saves and runs the file in a bottom terminal from its folder, reusing
  that terminal.
- `,t` (Neotest, pytest) shows results as signs and diagnostics; `]T` / `[T` jump between failed
  tests (Python only).
- `,d` (nvim-dap, nvim-dap-view; setup in `dotfiles/debug.lua`) in Python: one panel below,
  scopes first, and the program's terminal beside it. It opens on launch and stays after the
  program ends (`,du` hides it). `,de` hovers (the selection through `getregion` in visual mode),
  `,dw` watches, `,dC` runs to the cursor, `,dp` sets a log point. Breakpoint signs are in
  `dotfiles/icons.lua`. The adapter is Mason's `debugpy-adapter`, looked up when a session
  starts.

### The project's command

`<leader>m` (`dotfiles/project.lua`) runs one command at a time in the project's folder, the
nearest with a build file or `.git`. The command is the one typed with `<leader>mc` this session,
else `vim.g.project_command`, else a guess from the build file. Output goes to the quickfix list,
which opens only on failure. It runs in its own process group, which `<leader>mq` and leaving
Neovim kill. The `Entering directory` line it adds is how the list resolves relative paths.

### Clojure

clojure-lsp gives navigation, rename, diagnostics and formatting. Conjure evaluates in a REPL
(`,e`, `,l` log, `,t` tests, `,r` refresh, `,s` sessions). nvim-paredit edits s-expressions (`>)` /
`<)`, `,o` raises) and re-indents what a slurp or barf moves. Tab is `%` in Clojure only (normal,
visual, operator): in tmux Tab and Ctrl-i are one key.

A file's project is the nearest folder with `deps.edn`, `project.clj` or `bb.edn`.
`,cj` starts an nREPL with cider-nrepl in a terminal below (`clojure` for `deps.edn`, `lein` for
`project.clj`, else `bb nrepl-server 0` for `bb.edn`; `deps.edn` wins over `bb.edn`) and connects
when `.nrepl-port` appears. A running REPL is only connected; a dead one's `.nrepl-port` is
removed and a new REPL replaces its terminal. Versions are at the top of
`dotfiles/lang/clojure.lua`.
`,ct` shows or hides that terminal and leaves the cursor where it is; `,cq` stops it,
disconnects Conjure and removes the port file. Both only reach a REPL Neovim started.

The debugger is cider-nrepl's, through Conjure: `,dd` starts it, a form with `#break` or `#dbg`
stops when evaluated, and the other `,d` keys answer it.

With `deps.edn` the nREPL's `:main-opts` live in a `:cider/nrepl` alias, passed last to `-M`, so
the project's own aliases cannot run something else.
With `deps.edn` the REPL gets the `:dev` and `:test` aliases the file defines (keys of `:aliases`
that open a map, read from the text); `vim.g.clojure_aliases = ":dev:cljs"` in `.nvim.lua`
replaces the guess.

`'` quotes a form, so it gets no pair in Clojure.

blink.cmp's `omni` source calls Conjure's omnifunc, so completion includes what the REPL knows.

Conjure has no event for test results, so `dotfiles/lang/clojure_tests.lua` reads
`clojure.test`'s report from the log buffer and marks each failure as a diagnostic: a `FAIL` on the
line it names, an `ERROR` on the first stack frame outside Clojure and cider. A run replaces every
mark, `,tc` only its own test's.

clojure-lsp starts in every Clojure project without asking, and runs the project's own tool to
find the classpath (`lein classpath`, `clojure -Spath`, `npx shadow-cljs classpath`,
`bb print-deps`, `:classpath-cmd`): opening a repository runs its code.

## Pitfalls

- Zsh has `,r` and shfmt but no server and no tree-sitter (Neovim's syntax file is better).
- taplo 0.10.0 cannot read SchemaStore's catalog: TOML has no schema completion until taplo
  updates.
- `automatic_enable` is `mason_servers`, never `true`, or a stale Mason server runs.
- A formatter added to conform needs a `style_markers` entry. The repository's own `.rumdl.toml`
  and `.editorconfig` (`[*.{sh,bash}]`) make its files format on save.
- `LspAttach` keys must not replace a file type's `,` key (paredit's `,o`).
- Match code action kinds by prefix: ruff offers `source.organizeImports.ruff`, not the plain kind.
- The Clojure debugger's step into (`,di`) reads the called function from the saved file.
- Neovim sets `formatexpr` to the server's; `lsp.attach` clears it.
- Two servers on one filetype must agree on the position encoding; the extra one is pinned in
  its `after/lsp/` file (ruff to UTF-16).
- Conjure is limited to Clojure (`conjure#filetypes`); `K` and `gd` stay with the server.
- Conjure's log buffer is a Clojure file until marked `nofile`; `after/lsp/clojure_lsp.lua` skips
  it by name.
- Neovim tracks server progress from the first `vim.ui.progress_status()` call, which
  `progress.setup()` makes.

## Checks

`tests/code*.lua`, `files.lua`, `keys.lua`, `install.lua`; full: `tests/code.sh` (servers per
language, `,r`, `,t`, `,d`, `,cj`). `tests/nvim.sh` prints what each check covers.

## Changing it

- **A language server**: its lspconfig name in `settings.mason_servers` (or
  `system_servers` with its binary), settings in `after/lsp/<name>.lua` if any, run
  `macos/nvim/install.sh`, list the language in the README's "What you get" and "What is in
  it" lists, and an entry in `test_servers_per_language`.
- **A formatter**: a line in `formatters_by_ft`, a `style_markers` entry (`dotfiles/format.lua`),
  its program in `macos/nvim/Brewfile` (or Mason tools), a case in `tests/files.lua`.
- **A language for `,r`**: one line in `commands` in `run.lua` (or its name in the key's `ft`
  when the plugin knows it), a `run_case` in `tests/code.sh`.
- **Logic of one language**: a file in `dotfiles/lang/`; there is no registry of languages, since
  each tool already keeps its own list (`formatters_by_ft`, `commands`, `settings`).
- **A test adapter or debugger**: its plugin in `test.lua` / `debug.lua` with the new `ft`,
  its setup in `dotfiles/debug.lua`; check the plugin rule first.
