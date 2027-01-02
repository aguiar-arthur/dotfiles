# Context map

How the contexts relate. Read it when a change touches something another context relies on (a
row below); a change that stays inside one context needs only that context's doc.

## Relationships

Upstream offers, downstream consumes; a change upstream may break downstream.

| Upstream | Downstream | Contract | Checked by |
|---|---|---|---|
| Core | all | `settings.lua` keys (servers, tools, parsers, spell), `<leader>` / `,` split; `dotfiles.call`, which plugin specs use for a key or hook that loads its module when it runs | `tests/files.lua`, `install.lua`, `core.lua` |
| Core | Workspace, Code | `icons.lua` (diagnostic and breakpoint signs, completion kinds), `theme.lua` colors (git status, floats) | `tests/look.lua` |
| Core | Prose | `theme.lua` sets the formulas' group and draws the formulas again on a new theme; `palette.get()` colors the Markdown preview | `tests/look.lua` |
| Core | Install | delta's diff colors in `config/git/config` are Neovim's in Dracula | `tests/look.lua` |
| Core | Prose | the global conceal toggle (`<leader>uc`) is re-applied to render-markdown | `tests/toggles.lua` |
| Workspace | Code | blink.cmp's LSP capabilities reach servers started before the first insert | none (plugin wiring) |
| Workspace | Prose | mini.pairs leaves the backtick alone; Markdown adds its own pair | `tests/keys.lua` |
| Code | Prose | each adds its servers (texlab; rumdl, marksman) and uses the formatting rules; rumdl starts only under `format.markdown_markers` | `tests/keys.lua` |
| Core settings | Install | Install installs whatever the settings list | `tests/install.lua` |
| Install | Code, Prose | Mason packages; MacTeX and `~/.latexmkrc` by `macos/nvim/link.sh` | none (only a real install shows it) |
| Install | Care | `lib.sh` helpers; mole comes from `macos/apps/Brewfile`; the Brewfiles are what cleanup keeps | `tests/care.sh` |

## Keeping it true

A new cross-context fact is a row here, with its check, and nowhere else. A choice that stays in
one context is in that context's doc. A row with "none" is a known gap.
