# Core

How Neovim starts, the settings a user changes, the global keys and toggles, treesitter and the
look. Every other context builds on this one (see [map](map.md)).

## Language

- **settings**: the table in `lua/config/settings.lua`, merged with the untracked `local.lua`.
- **trusted `.nvim.lua`**: a project file Neovim runs (`exrc`) once approved with `:trust`.
- **global toggle**: a `<leader>u` key that changes every window and buffer, also later ones.
- **generation**: the counter each global toggle bumps, so a buffer gets the values once.
- **prose filetypes**: `tex`, `markdown`, `org`, `text`, `gitcommit`, `plaintex`; spelling and conceal
  are on there only.

## How it works

Neovim 0.12 or newer (`ui2`, `vim.ui.progress_status()`).

`<Space>` is the leader, `,` the local leader; which-key lists the keys after a short pause.
`<leader>` keys work everywhere, `,` keys depend on the file type (see [code](code.md)).
`C-h/j/k/l` move between windows and tmux panes (see [workspace](workspace.md)). Neovim's own keys
(splits, `]b` / `[b`, `gcc`, `C-w d`) are not repeated under `<leader>`, except the LSP ones.
`<Esc>` clears the search highlight (Neovim's `nohlsearch` package clears it after `updatetime`).

The `<leader>u` toggles are global: values live in `toggles.lua`, set once at startup after
`options.lua`. Each toggle bumps the generation; `BufWinEnter` applies the values to buffers that
have not seen the latest one, so a `:setlocal` lasts until the next toggle. Values an ftplugin
sets are replaced when the buffer first opens, unless `vim.b.keep_local_opts = true`. In a review
`<leader>uw` changes nothing. Conceal is 2 for the prose file types and 0 for every other.

Treesitter highlights every language with a parser except LaTeX (vimtex's syntax), and indents
only `settings.treesitter_indent`. Folds come from treesitter (`foldexpr`).

### Look

- **Messages**: ui2 (`options.lua`), `cmdheight = 0`. The `:` line shows only while typing;
  messages go to ui2's message window (`targets = "msg"`), a float on the editor's color with a
  purple border (`UserMessageBorder`), 30% `winblend`, that fades after a few seconds. Long output
  folds behind `[+N]` (`g<`). `windows.lua` sets the `winhighlight` of ui2's windows on their
  `FileType` (`cmd`, `pager`, `msg`), since ui2 maps only `Normal`.
- **Statusline** (`dotfiles/statusline.lua`, mini.statusline): mode, git, diagnostics, a macro
  being recorded, progress, language servers, file type (encoding and line endings only when not
  utf-8 / unix) and `line:column percent`, between rounded caps in the mode's color on the menu
  background. The caps are groups rebuilt on `ColorScheme`; recording redraws the line.
- **Winbar**: dropbar's path and symbols (` %f%m` until dropbar loads). `windows.wants_bar` decides,
  also for dropbar's `enable`: no bar in a review's tab, floats and terminals, and a winbar set by
  someone else stays.
- **Tab line** (`dotfiles/tabline.lua`): the current tab is a purple pill with its file's icon; a
  review is pink text on the editor's color (see [git](git.md) for its label).
- **Colors** (`dotfiles/theme.lua`): one float style (purple border and title on the menu
  background), git status in the colors of gitsigns' marks, references underlined, inlay hints
  gray italics, notifications framed in their level's color, diff colors as tinted backgrounds.
  Inactive windows are darker (`NormalNC`) and only the active one has a cursorline. Signs and
  virtual text share `dotfiles/icons.lua`.
- **Motion**: Snacks smooth scroll at 100 ms; smear-cursor's trail (`settings.smear_cursor`,
  `<leader>uM`); `<leader>uz` zen, `<leader>uD` dim.
- **Dashboard**: Snacks, shown again after the last file closes. Its logo is `dashboard/clock.sh`
  in a `terminal` section with `ttl = 0`, two frames a second.

### Windows and buffers

`dotfiles/windows.lua`, `dotfiles/buffers.lua`. The dashboard that follows the last file takes
that file's window; a file shown in several windows leaves one. `:q` on the last window of a tab
showing a file or the dashboard also closes the auxiliary splits beside it (any `buftype`: tree,
terminals, quickfix, help), at once, since a Snacks picker closes its windows a loop later. A
running shell ends with Neovim; a modified file still asks. A review's tab is left to codediff.
`<leader>bd` does nothing on the dashboard, closes the tree when the tree has the focus, and in a
terminal deletes the buffer without Snacks' `TermClose` notice.

### Spelling

`en_us` and `pt_br` in prose file types. `zg` writes to the versioned `spell/en.utf-8.add`,
compiled at startup when newer.

### Per-project settings

A trusted `.nvim.lua` in the start folder or any folder above runs at startup (`exrc`, nearest
first; `vim.o.exrc = false` stops the walk):

```lua
vim.g.disable_autoformat = true
vim.lsp.config("basedpyright", { settings = { basedpyright = { analysis = { typeCheckingMode = "strict" } } } })
```

Neovim asks before running a new or edited one (`v` shows it, `:trust` approves). A trusted one
also lets prettier run (see [code](code.md)). `.editorconfig` files are followed.

## Pitfalls

- `<A-j>` / `<A-k>` reindent the moved lines only when the move worked; they catch `E16`.
- `foldexpr` runs treesitter only where `buftype` is empty, or a float closed inside an autocmd
  breaks the global fold refresh (`<leader>gz`) with `Invalid buffer id`.
- Neovim's ftplugins for Lua, Markdown, help and query call `vim.treesitter.start()` after the
  `FileType` autocmds; turning treesitter off must happen later (`vim.schedule`).
- `:checkhealth snacks` errors in a headless Neovim (no `UIEnter`) and under `Snacks.image` are
  not real.
- smear-cursor's trail is floating windows that stay in a tab: count only tiled windows.
- ui2 is a private, experimental module that draws only with a UI attached: the quick tests check
  its modules exist, `test_look` that it draws. Its call is in a `pcall`; turning it off is
  deleting that line.
- which-key watches the buffer of the last `BufEnter`. `nvim_win_set_buf` into another window
  (Conjure's log, opened when it tries to connect to an nREPL) fires one without a `BufEnter` back, so with
  clojure-lsp's `LspAttach` clearing the file's triggers nothing rebuilt them and `<Space>` did
  nothing until the file was opened again. `autocmds.lua` replays which-key's own `BufEnter` for
  the buffer that is current.

## Checks

`tests/core.lua`, `look.lua`, `toggles.lua`, `keys.lua`, `autocmds.lua`, `treesitter.lua`,
`files.lua`; full: `test_look` and `test_windows` in `tests/core.sh`. `tests/nvim.sh` prints
what each check covers.

## Changing it

- **A new setting**: add it to `settings.lua` with its default, read it with
  `require("config.settings")`, and show it in the README's per-machine example if users
  would change it.
- **A new global toggle**: a `M.option` or `global(...)` line in `toggles.lua` `M.map()`, a check
  in `tests/toggles.lua`.
- **A color**: an override in `dotfiles/theme.lua`, in the function of its subject (editor, diff,
  floats, bars); a group named in two of them stops the colorscheme from loading, which
  `tests/look.lua` catches.
- **A new global key**: `keymaps.lua` (or its plugin's `keys`), a `desc`, a which-key group in
  `ui.lua` if it opens a new `<leader>` prefix.
