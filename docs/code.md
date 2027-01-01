# Code

Language servers, formatting, the `,` keys that run, test and debug a file, and the project's
own command; Python in detail. Its relationships are in [map](map.md).

## Language

- **Mason server**: a server in `settings.mason_servers` (lspconfig name = Mason package),
  installed by Mason; `vim.lsp.enable` turns on exactly these.
- **system server**: a server in `settings.system_servers` (rumdl), enabled only
  when its binary is on `PATH`.
- **style marker**: a project file that declares a formatter's style (`stylua.toml`,
  `[tool.ruff]`, …); without one, nothing formats on save.
- **local leader keys**: `,` keys that exist only in the file types that have them.

## How it works

### Servers

`dotfiles/lsp.lua` sets them up when nvim-lspconfig loads.

- Mason installs `settings.mason_servers` and `settings.mason_tools` (shellcheck, debugpy). Nothing
  installs at startup: after adding one, run `macos/nvim/install.sh`.
- rumdl (`macos/nvim/Brewfile`) is enabled when its binary exists. stylua,
  shfmt and prettier also come from that Brewfile.
- blink.cmp, a dependency of nvim-lspconfig, adds its completion capabilities to every server.
- JavaScript, TypeScript, C, C++ and Rust have a server and a parser, with no formatter
  marker, tests or debugger of ours; `<leader>lf` formats through the server. The `ruby` parser is
  for files `,r` runs.
- `LspAttach` (`lsp.attach`) maps the LSP pickers (Neovim's `grn` / `gra` / `grx` stay); a picker
  key warns when no server on the buffer offers the method. It clears `formatexpr` (so `gq` wraps
  prose) and maps `,o` (organize imports) only when the server offers it and the file type has no
  `,o`.
- One Python: `dotfiles.python` is what `,r`, the debugger and basedpyright
  (`python.pythonPath`, set in `before_init` unless the project or machine set one) use, so a
  `.venv` works without activating it. `before_init` changes `config.settings` in place (a new
  table never reaches the server). The root is lspconfig's markers or the file's folder.
  neotest-python keeps its own lookup (`venv/`, Poetry, Pipenv, uv). An active `$VIRTUAL_ENV`
  comes first in both.
- Code lenses show for every server that sends them (`grx` runs one, `<leader>uC` hides them).
- `dotfiles/progress.lua` turns `LspProgress` into native progress messages (`nvim_echo`,
  `kind = "progress"`, one id per client and token): the statusline shows
  `vim.ui.progress_status()`, ui2 shows the message, Ghostty draws its bar (OSC 9;4). A task with no
  percentage counts as 0% until it ends.
- `vim.lsp.linked_editing_range` is on (html renames the closing tag); document colors are
  Neovim's default. On-type formatting stays off: it would restyle code with no style marker.
- Diagnostics: virtual lines on the cursor line, virtual text on the others, signs from
  `dotfiles/ui/icons.lua`.
- Python: ruff uses UTF-16 positions like basedpyright and has hover off (`K` is
  basedpyright's); organize imports is ruff's.
- `*.json.*` files are JSON; prettier gets `--parser json` for them.

### Formatting

conform formats on save (stylua, ruff, shfmt, prettier, rumdl; taplo through the
LSP fallback), only in projects with that tool's style marker (`style_markers` in
`dotfiles/format.lua`: `stylua.toml`, `[tool.ruff]`, an `.editorconfig` section for the shell,
`.rumdl.toml`, …). A bare `.editorconfig` or `pyproject.toml` does not count.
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
  scopes first, and the program's terminal beside it; it opens on launch and stays after the
  program ends. The adapter is Mason's `debugpy-adapter`, looked up when a session starts.

### The project's command

`<leader>m` (`dotfiles/project.lua`) runs one command at a time in the project's folder, the
nearest with a build file or `.git`. The command is the one typed with `<leader>mc` this session,
else `vim.g.project_command`, else a guess from the build file. Output goes to the quickfix list,
which opens only on failure. It runs in its own process group, which `<leader>mq` and leaving
Neovim kill. The `Entering directory` line it adds is how the list resolves relative paths.

## Pitfalls

- Zsh has `,r` and shfmt but no server and no tree-sitter (Neovim's syntax file is better).
- taplo 0.10.0 cannot read SchemaStore's catalog: TOML has no schema completion until taplo
  updates.
- A formatter added to conform needs a `style_markers` entry. The repository's own `.rumdl.toml`
  and `.editorconfig` (`[*.{sh,bash}]`) make its files format on save.
- `LspAttach` keys must not replace a file type's `,` key.
- Match code action kinds by prefix: ruff offers `source.organizeImports.ruff`, not the plain kind.
- Neovim sets `formatexpr` to the server's; `lsp.attach` clears it.
- Two servers on one filetype must agree on the position encoding; the extra one is pinned in
  its `after/lsp/` file (ruff to UTF-16).
- Neovim tracks server progress from the first `vim.ui.progress_status()` call, which
  `progress.setup()` makes.

## Checks

`tests/code*.lua`, `files.lua`, `keys.lua`, `install.lua`; quick: `lua-language-server`'s check
of the config; full: `tests/code.sh` (servers per language, `,r`, `,t`, `,d`).

## Changing it

- **A language server**: its lspconfig name and Mason package in `settings.mason_servers` (or
  `system_servers` with its binary), settings in `after/lsp/<name>.lua` if any, run
  `macos/nvim/install.sh`, list the language in the README's "What you get" and "What is in
  it" lists, and an entry in `test_servers_per_language`.
- **A formatter**: a line in `formatters_by_ft`, a `style_markers` entry (`dotfiles/format.lua`),
  its program in `macos/nvim/Brewfile` (or Mason tools), a case in `tests/files.lua`.
- **A language for `,r`**: one line in `commands` in `run.lua` (or its name in the key's `ft`
  when the plugin knows it); a plain setting, so no check.
- **Logic of one language**: `dotfiles/<language>.lua`, a folder once it needs two files; there is
  no registry of languages, since each tool already keeps its own list (`formatters_by_ft`,
  `commands`, `settings`).
- **A test adapter or debugger**: its plugin in `test.lua` / `debug.lua` with the new `ft`,
  its setup in `dotfiles/debug.lua`; check the plugin rule first.
