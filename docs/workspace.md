# Workspace

Finding, moving and editing: pickers, the file tree, terminals, sessions, motions and text
objects, completion and snippets, sharing code, and git. Its relationships are in
[map](map.md).

## How it works

Snacks does pickers, the file tree, terminals, notifications and the dashboard; a new need there
uses it first. File names in the tree and pickers take their git status color from
`dotfiles/ui/theme.lua` (modified is cyan).

mini.pairs works in files, not on the `:` line. mini.ai text objects work in every language with a
treesitter parser; nvim-treesitter-textobjects gives the function and class queries and
`]f` / `[f`, `]a` / `[a`.

`<leader>r` replaces with ripgrep, `<leader>R` with ast-grep (`$A` meta-variables), both in
grug-far. `<leader>cl` copies a gitbrowse permalink; `<leader>gO` opens it.

Completion (blink.cmp): `<Tab>` in normal mode stays `<C-i>` (Clojure maps it to `%`, see
[code](code.md)); in insert mode it jumps to the next snippet field, then moves in the menu. On the
`:` line `<Tab>` completes and `<CR>` runs the line as shown. Snippets are friendly-snippets
through `vim.snippet`. Menu items show their kind's mini.icons icon and color
(`dotfiles/ui/icons.lua`), at a priority above the cursorline. `<C-j>` / `<C-k>` only move between
windows, also in pickers.

`<leader>t` has three terminals (float, bottom, right). In a terminal every key goes to the
program; a quick double `Esc` or `C-\ C-n` returns to Neovim. `<C-/>` (and `<C-_>`, what a terminal
without the kitty keyboard protocol sends) hides one of the three, mapped in their own `win.keys`
so lazygit keeps it.
which-key does not open in terminal mode; the `<leader>t` group label lists these keys.

`<leader>cs` copies the path from the git root with a fenced code block; on a block selection it
uses screen columns (`virtcol`) and lengthens the fence when the code has one.

The float terminal and lazygit share `dotfiles/ui/float.lua`: a rounded Snacks float with a title,
92% × 90% of the editor, backdrop 60 (pickers too). Hiding keeps the program running; Snacks
refits it on resize.

### Git

Everything git is under `<leader>g`. gitsigns marks hunks and maps the buffer-local keys
(`dotfiles/git.lua`); lazygit (`<leader>gg`, in the shared float) does the rest. The log, status
and pull request pickers are Snacks'; the log's Enter focuses the diff instead of checking the
commit out. `<leader>gD` (or `git difftool -d <rev>` in a shell) opens Neovim's built-in
`nvim.difftool` on two folders, in a nested Neovim.

## Pitfalls

- A picker another plugin adds (`todo_comments`) exists only once that plugin loads, so its key
  goes in that plugin's `keys`, not in `snacks.lua`.
- blink.cmp inserts the selected item on the `:` line: `<CR>` must not `accept` there, or a
  command needs a second `<CR>`.
- In a `:diffthis` window `]c` / `[c` are Vim's own, not gitsigns'.
- `nvim -d` and `nvim --headless` start no session (`dotfiles/session.lua`), or a diff or a script
  run in the repository would overwrite its session; and `-d` keeps netrw, which `:DiffTool` needs
  for two folders, instead of the Snacks explorer.
- `getregion` pads a block selection while `virtualedit` has `block`; `share.lua` turns it off
  around the call. `tests/share.lua` runs with the real config (under `nvim -l` it is off).

## Checks

`tests/workspace.lua`, `share.lua`, `keys.lua` (also `]c` / `[c`); quick: `nvim -d` on two
folders; full: `tests/workspace.sh` (moving between the tree and the code).
Everything else here is plugin defaults.

## Changing it

- **A picker key**: one `key(...)` line in `snacks.lua` with `picker("<source>")`; a git picker
  in the Snacks spec of `plugins/git.lua`.
- **A gitsigns key**: in `dotfiles/git.lua` (buffer-local).
- **A plugin for editing**: first check the plugin rule in `AGENTS.md`; add its spec to
  `editor.lua` and its keys with `desc`.
