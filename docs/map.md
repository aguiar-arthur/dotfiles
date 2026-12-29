# Context map

How the contexts relate. Read it when a change touches something another context relies on (a
row below); a change that stays inside one context needs only that context's doc.

## Relationships

Upstream offers, downstream consumes; a change upstream may break downstream.

| Upstream | Downstream | Contract | Checked by |
|---|---|---|---|
| Core | all | `settings.lua` keys (servers, tools, parsers, org, spell), `<leader>` / `,` split; `dotfiles.call`, which plugin specs use for a key or hook that loads its module when it runs | `tests/files.lua`, `install.lua`, `core.lua` |
| Core | Workspace, Code | `icons.lua` (diagnostic and breakpoint signs, completion kinds), `theme.lua` colors (git status, floats) | `tests/look.lua` |
| Core | Org | `icons.AGENDA` heads the dashboard's blocks; `winborder` draws the border of the agenda's float | `tests/org.lua` |
| Core | Org, Prose | `theme.lua` sets Org's, sniprun's and the formulas' groups and draws the formulas again on a new theme; `palette.get()` colors the Markdown preview | `tests/look.lua` |
| Core | Install | delta's diff colors in `config/git/config` are Neovim's in Dracula | `tests/look.lua` |
| Core | Org | `org` in `toggles.prose` (spelling, conceal); treesitter highlighting (`<leader>uT`) is Org's only highlighting | full: `test_org` |
| Core | Prose | the global conceal toggle (`<leader>uc`) is re-applied to render-markdown | full: `test_markdown` |
| Workspace | Org | `Snacks.image` shows a slide's pictures where the terminal can; without it a slide shows a label | none (the plugin tests itself) |
| Workspace | Code | blink.cmp's LSP capabilities reach servers started before the first insert | none (plugin wiring) |
| Workspace | Code | `dotfiles.buffers.close_terminal`, which `,cq` calls to end the REPL without an error notice | full: `test_clojure` |
| Workspace | Prose | mini.pairs leaves the backtick alone; Markdown adds its own pair | `tests/keys.lua` |
| Code | Org | `dotfiles.python.venv`, the Python `,be` and `,bw` run with | `tests/org.lua` |
| Code | Prose | each adds its servers (texlab; rumdl, marksman) and uses the formatting rules; rumdl starts only under `format.markdown_markers` | `tests/keys.lua`; full: `test_tex`, `test_markdown` |
| Core settings | Install | Install installs whatever the settings list | `tests/install.lua`, `fresh` |
| Install | Code, Prose | Mason packages; MacTeX and `~/.latexmkrc` by `macos/nvim/link.sh` | `fresh` |

## Keeping it true

A new cross-context fact is a row here, with its check, and nowhere else. A choice that stays in
one context is in that context's doc. A row with "none" is a known gap.
