# Install

Getting a Mac from nothing to this setup, and keeping it there: Homebrew and the parts in
`macos/` (their Brewfiles, `install.sh` and `link.sh`), the Mason packages, parsers and spell
files Neovim needs, the plugin lockfile, the shell, prompt and terminal, and Claude Code. Its relationships
are in [map](map.md).

## Language

- **part**: one folder in `macos/` (`nvim`, `terminal`, `tmux`, `apps`) with its own
  `Brewfile`, `install.sh` and `link.sh`; it installs alone, so a machine whose
  shell and terminal must stay as they are runs only `macos/nvim/install.sh` (and
  `macos/tmux/install.sh` for tmux, which is a part of its own for that reason).
- **step**: one of `brew`, `link`, `whichkey`, `nvim` in a part's `install.sh`; a failed step does
  not stop the others, and a failed part does not stop `macos/install.sh`.
- **lockfile**: `config/nvim/lazy-lock.json`, the plugin commits; the way back after a bad
  update.

## How it works

`macos/install.sh` runs each part's `install.sh` (terminal, tmux, apps, nvim) and ends with `Done.`
or `Failed: <parts>`; a part runs its steps (`brew`, `link`, then `nvim`) and ends with
`Done: <part>.` or `Failed: <steps>`. The nvim step needs `~/.config/nvim` linked to this
repository: `Lazy! restore` puts plugins at the lockfile's commits (and runs their `build` steps),
then `dotfiles.install` installs the Mason packages, parsers (`tree-sitter` CLI), orgmode's
`org` parser and non-English spell files. Parsers are also updated, since the restored
nvim-treesitter's queries can fail an older parser. Everything is idempotent; installed programs
are not upgraded (`brew bundle --no-upgrade`).

The tmux part's `whichkey` step clones whichkey-tmux into `~/.config/tmux/plugins/whichkey-tmux`,
or pulls it (fast-forward only) when it is already that clone, and stops without touching a folder
holding anything else. It follows `main`; a failed pull keeps the clone and passes.

TeX is MacTeX without GUI apps (`mactex-no-gui`). latexindent comes from Homebrew with its Perl
modules (TeX Live's needs `YAML::Tiny`), first on `PATH`.

Each `link.sh` links its files, moving what was there to `<name>.bak.<timestamp>` beside it (the
three newest are kept). The terminal part adds one marked block (`# >>> dotfiles >>>`) to
`~/.zshrc` that sources `dotfiles.zsh`. Lines start with `ok` when nothing changed. That block also
activates the apps part's rbenv.

`config/claude/` is Claude Code's setup for every project on the machine. `macos/apps/link.sh`
links its `CLAUDE.md` and status line into `~/.claude/` and merges its `settings.json` into
`~/.claude/settings.json`, which Claude Code writes itself and so is not linked: missing keys are
added, lists get the missing items, a value already there wins and a non-JSON file is left alone.
What is removed or changed in `config/claude/settings.json` stays in the machine's file until edited
by hand.

`config/notify/notify.sh` belongs to no agent. It reads stdin, a JSON object with `message` and
`cwd` or plain text as the message, and titles the notification with `NOTIFY_APP`, when set, and
the folder's name. Claude Code calls it from its `Notification` hook; another agent does the same
from its own.

`prefix P` in tmux runs `config/tmux/project.sh`: the git repositories zoxide knows, picked with
fzf, each in its own session. zoxide learns folders from the zsh block of the terminal part.

## Pitfalls

- The scripts link from the repository root (`DOT` in `lib.sh`); a part finds its own files
  through `HERE`, set before it sources `lib.sh`.
- Homebrew loads a third-party tap only once trusted; `step_brew` runs `brew trust` first.
- `:Lazy update` and `:Lazy sync` rewrite `lazy-lock.json`; the tests fail if it changes.
- Mason installs nothing at startup: a new server needs `macos/nvim/install.sh`.
- Mason's Python tools run from a venv tied to Homebrew's Python minor version; after a
  `brew upgrade` to a new one `dotfiles.install.mason` counts them missing, `install.sh` reinstalls
  them and the quick tests report them broken.
- Every network step has a timeout or a failure path. The Homebrew installer's download is
  checked before it runs. `run()` catches each step's error and ends with `+cquit 1`.
- The zsh block runs last in `~/.zshrc`. fzf's keys come from `fzf --zsh` after `bindkey -e`. The
  left Option sends `Esc+` (`Alt-c`, Neovim's `<A-j>` / `<A-k>`); the right one types characters.
  eza aliases, fzf keys, completion, `z`, suggestions and syntax colors exist only in an interactive
  shell; syntax highlighting is the last thing the file loads.
- A bell from a tmux session that is not on screen never reaches the terminal, so
  `terminal_bell` only marks the window; the `Notification` hook (`notify.sh`) is what tells you,
  through macOS, which must allow notifications from Script Editor.
- `macos/apps/link.sh` sets the key repeat with `defaults`; apps see it after the next login.
- tmux passes extended keys on (`extended-keys`), or `Shift-Enter` and `Ctrl-Tab` reach Neovim as
  plain ones.
- Starship's `add_newline` is off; the `prompt_gap` precmd hook, added after Starship's, prints the
  blank line from the second prompt on; `clear` is a function that keeps the prompt at the top.
- A prompt pill is a cell background between U+E0B6 and U+E0B4, easy to lose in an editor:
  check with `python3` and `unicode_escape` (Lua code uses `\u{E0B6}`). Ghostty draws the
  Powerline glyphs itself and leaves cells with their own background opaque.
- Ghostty reads `~/.config/ghostty/config.ghostty`, but a non-empty
  `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty` wins over it.
- Ghostty has no profiles. `present` (in `dotfiles.zsh`) opens a new window with
  `~/.config/ghostty/presentation.ghostty` loaded on top of `config.ghostty`: a larger font, no
  blur or transparency. Edit that file to change the talk look; Neovim's own settings are untouched.
- Ghostty spreads what does not fit a whole cell over the four edges
  (`window-padding-balance`), so the margins fit any screen.
- Ghostty's `TERM` is `xterm-ghostty`; `tmux.conf` gives it the same features as
  `xterm-256color`. Its shell integration leaves the cursor shape alone (`no-cursor`): the config
  sets a bar.
- `C-h/j/k/l` move between tmux panes, except in a pane running Neovim (found with `ps`), which
  gets the key; vim-tmux-navigator runs `tmux select-pane` at Neovim's edge.
- Git reads `~/.config/git/config` and `ignore` on its own; `~/.gitconfig` wins over them and holds
  a machine's name, email and credentials. They belong to the terminal part.
- `config/git/config` sets no `pull.rebase` or signing. Its pager is delta, so both parts that use
  git (terminal, tmux for lazygit) have it in their Brewfile. The terminal's `link.sh` warns when
  `~/.gitconfig` stores logins in plain text; macOS's git uses the Keychain. `merge.conflictStyle =
  zdiff3`; `rerere` replays a recorded resolution without staging it.
- lazygit's theme is linked to its default path, not set with `LG_CONFIG_FILE` (a missing file
  makes lazygit exit).
- whichkey-tmux lives outside this repository; `tmux.conf` loads it through `if-shell`, so tmux
  starts without it (prefix `Ctrl-b`). In auto mode it takes over the prefix (`tmux show -g
  prefix` prints `None`). `set -g theme terminal` (tmux 3.6+) gives menus the terminal's palette.
- Only plugins and parsers are pinned; Mason packages, Homebrew programs and the nREPL / CIDER
  versions (`versions` in `dotfiles/clojure/repl.lua`) move only through [Updating](#updating).

## Checks

`tests/install.lua`; quick: the version bump of `macos/update.sh`, the zsh, Claude Code, tmux
(`tests/tmux.sh`), Ghostty (`+validate-config`), shell and lockfile checks in `tests/nvim.sh`;
full: `install` in `tests/lib.sh`, and `fresh` in a throwaway folder.

## Updating

Nothing updates itself, so do it on purpose, about once a month (Dependabot only bumps the
workflows' actions). `macos/update.sh` does it all and goes on past a failed step: `brew update`
and `brew upgrade`, `Lazy! update` (the one place `:Lazy update` is right), Mason packages with a
newer version and the parsers (`dotfiles.install.run(true)`, which also gives Mason's Python tools a
venv for a new Python), the newest stable nREPL and CIDER (Clojars) in `dotfiles/clojure/repl.lua`
and zizmor (PyPI) in `security.yml`, whichkey-tmux, then `tests/nvim.sh full`. It ends with
`git diff --stat`.

Then read `git diff config/nvim/lazy-lock.json`; `git checkout` of the lockfile and `:Lazy restore`
are the way back. After a Neovim update check `ui2` in a real terminal (see [core](core.md)); if it
breaks, deleting its line in `options.lua` is the way out. Within a year of a new TeX Live,
`sudo tlmgr update --self --all` updates the TeX packages (the script never asks for a password).
Commit the lockfile and the versions together.

## Changing it

- **A program**: one line in the `Brewfile` of the part that needs it (`macos/apps/Brewfile`
  when it belongs to no other part); a third-party tap needs nothing more, `step_brew`
  trusts it. Then the README's part table.
- **A Mason tool, parser or spell language**: the list in `settings.lua` (see [core](core.md));
  `install.lua` picks it up.
- **A new link**: one `link <src> <dst>` line in the part's `link.sh`; then the README's part
  table and "What the `link.sh` files do".
- **A new part**: a folder in `macos/` with a `Brewfile` and an `install.sh` that sets `HERE`,
  sources `../lib.sh` and calls `run_steps`; add it to the loop in `macos/install.sh` and to
  the README's part table.
