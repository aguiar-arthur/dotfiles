# Workspace

Finding, moving and editing: pickers, the file tree, terminals, sessions, motions and text
objects, completion and snippets, sharing code, and Claude Code. Its relationships are in
[map](map.md).

## How it works

Snacks does pickers, the file tree, terminals, notifications and the dashboard; a new need there
uses it first. File names in the tree and pickers take their git status color from
`dotfiles/theme.lua` (modified is cyan).

mini.pairs works in files, not on the `:` line. mini.ai text objects work in every language with a
treesitter parser; nvim-treesitter-textobjects gives the function and class queries and
`]f` / `[f`, `]a` / `[a`.

`<leader>r` replaces with ripgrep, `<leader>R` with ast-grep (`$A` meta-variables), both in
grug-far. `<leader>cl` copies a gitbrowse permalink; `<leader>gO` opens it.

Completion (blink.cmp): `<Tab>` in normal mode stays `<C-i>` (Clojure maps it to `%`, see
[code](code.md)); in insert mode it jumps to the next snippet field, then moves in the menu. On the
`:` line `<Tab>` completes and `<CR>` runs the line as shown. Snippets are friendly-snippets
through `vim.snippet`. Menu items show their kind's mini.icons icon and color
(`dotfiles/icons.lua`), at a priority above the cursorline. `<C-j>` / `<C-k>` only move between
windows, also in pickers.

`<leader>t` has three terminals (float, bottom, right). In a terminal every key goes to the
program; a quick double `Esc` or `C-\ C-n` returns to Neovim. `<C-/>` (and `<C-_>`, what a terminal
without the kitty keyboard protocol sends) hides one of the three, mapped in their own `win.keys`
so lazygit and Claude keep it.
which-key does not open in terminal mode; the `<leader>t` group label lists these keys.

`<leader>cs` copies the path from the git root with a fenced code block; on a block selection it
uses screen columns (`virtcol`) and lengthens the fence when the code has one.

### Claude Code

claudecode.nvim (the protocol of Claude Code's VS Code extension) loads on a `<leader>a` key or
`:ClaudeCode`. Its server listens on `127.0.0.1` and accepts the `claude` process holding the token
in `~/.claude/ide/<port>.lock` (0600). What Claude sees goes to Anthropic with the conversation.

- `focus_after_send` is off: `<leader>ab` keeps you in the code; `<leader>as` / `aS`,
  `<leader>ak` and `<leader>ah` focus Claude.
- `<leader>ak` sends the line or selection as `@path#L10-20` (relative to the working directory)
  with a question typed in Neovim. `<leader>ah` (in a review) sends the hunk under the cursor as a
  diff with its file, function and the review's label; `<leader>aV` asks about the branch's
  `git diff` (see [git](git.md)).
- All of them go through `claude.send`: a connected Claude gets the text at once; otherwise one
  opens without focus and the text is written once it connects (plus `connection_wait_delay`),
  giving up after 15 s.
- The selection Claude sees pauses in a buffer named like a secret (`.env*`, `*.pem`, `*.key`,
  `id_*`, `.netrc`, `credentials`, `secret`). `<leader>ak` and `<leader>ah` refuse such a file
  (`claude.refuse`). Claude's own tools are denied reading secrets by `macos/nvim/link.sh` (see
  [install](install.md)).
- A window showing Claude (not its float) is hidden before a session is saved, so a restored
  session does not start `claude`.
- A proposed diff opens in a new tab without the Claude float; `<leader>aa` / `<leader>ad` accept
  or reject it.
- A Claude out of sight notifies through `TermRequest`: OSC 9 messages are shown, OSC 9;4 progress
  is ignored, `TermClose` says it exited. claudecode stops naming a Claude whose job ended as
  active before `TermClose`, so `dotfiles/claude.lua` marks Claude's buffer when it opens
  (`b:dotfiles_claude`) and `TermClose` reads the mark.

Claude, the float terminal and lazygit share `dotfiles/float.lua`: a rounded Snacks float with a
title, 92% × 90% of the editor, backdrop 60 (pickers too). Hiding keeps the session; Snacks refits
it on resize.

## Pitfalls

- A picker another plugin adds (`todo_comments`) exists only once that plugin loads, so its key
  goes in that plugin's `keys`, not in `snacks.lua`.
- blink.cmp inserts the selected item on the `:` line: `<CR>` must not `accept` there, or a
  command needs a second `<CR>`.
- `getregion` pads a block selection while `virtualedit` has `block`; `share.lua` turns it off
  around the call. `tests/share.lua` runs with the real config (under `nvim -l` it is off).
- `dotfiles/claude.lua` uses undocumented claudecode.nvim functions (`claudecode.terminal`'s
  `get_active_terminal_bufnr`, `toggle_open_no_focus`, `open`, `send_to_terminal`;
  `claudecode.selection`'s `enable`, `disable`, `state`; `claudecode`'s `is_claude_connected`,
  `state`). `tests/workspace.lua` reads the real plugin for them and fails if one is renamed.
- With a float, `toggle_open_no_focus` leaves the cursor in Claude; `claude.send` focuses with
  `terminal.open`, not `ClaudeCodeFocus` (a toggle).

## Checks

`tests/workspace.lua`, `share.lua`, `keys.lua`; full: `tests/workspace.sh` (terminals, the tree
and pickers, Claude, sessions).
Everything else here is plugin defaults.

## Changing it

- **A picker key**: one `key(...)` line in `snacks.lua` with `picker("<source>")`.
- **A plugin for editing**: first check the plugin rule in `AGENTS.md`; add its spec to
  `editor.lua` and its keys with `desc`.
