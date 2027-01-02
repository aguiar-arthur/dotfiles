# Tests

How a change is checked: `tests/run.sh` and its files, where a new check goes, and how to
check by hand what the suite cannot. Every other context names its own checks; this one says
how they are built. Its relationships are in [map](map.md).

## Files

`tests/run.sh` is the one command and prints what every check covers. `tests/lib.sh` holds the
shell helpers (`check`, `tool`, `lua_check`), `tmux.sh` and `care.sh` the shell checks of their
programs, and `tests/lib.lua` the Lua ones: `T.case` (a named group), `T.stub` (a fake undone after
its case), `T.eq`, `T.dir` (a temporary project), `T.config`, `T.skip`, `T.done`. The headless
checks are `tests/*.lua`, run with the real config through `lua_check`; `tests/modules.lua` loads
every module alone (`nvim -l`).

## How it works

Run `tests/run.sh` by hand after any change. It skips what is not installed, never touches the real
home or clipboard, and fails if `lazy-lock.json` changes. It points `XDG_STATE_HOME` at a temporary
folder, and `the tests leave your sessions alone` checks no session was written. Each check prints
`pass`, `skip` with the reason, or `FAIL` with what was wanted and what came back; the last line is
the count. A headless check missing a program calls `T.skip(name, reason)`, printed as a `skip`
line below its `pass`.

A check is for our own code, a key that must not collide, or a pitfall a plugin cannot know
about. What Neovim or a plugin already does, and a plain setting, gets none.

Where a new check goes:

- Headless: a `T.eq` in a `T.case` of the `tests/<area>.lua` it tests (or a new file and a
  `lua_check` line in `main()`), with fakes for the clipboard, browser or Mason. A case
  runs in `xpcall`, opens what it needs itself, and sets fakes with `T.stub(table, key, value)`,
  undone when the case ends. `T.done()` quits Neovim, so it is the file's last line.
- Shell: a function in `run.sh`, `tmux.sh` or `care.sh` and its `check` or `tool` line in `main()`.
- Wait for a signal (`vim.wait`, `tmux_until`), not a `sleep`, except where there is nothing to
  wait for.
- tmux keys need an attached client (`script -q /dev/null tmux attach`) and `send-keys -K`. `-K`
  goes past a popup and acts on the wrong client: where a popup is involved, type into the
  terminal's input instead (`tmux_keys`).

## CI

`.github/workflows/tests.yml` runs the suite on a macOS runner: it installs the programs the
checks use (and `rust`, which sniprun's build step needs), links Neovim, restores the plugins and
runs `dotfiles.install`. There is no TeX or tmux there; those checks skip. A newer push cancels the
run.

`.github/workflows/security.yml` runs on push, pull request and every Monday: ShellCheck (not
`config/zsh/`), gitleaks on the full history (`gitleaks git` locally) and zizmor (version moves with
[Updating](install.md#updating)). Actions are pinned to a commit SHA, the token is read-only, and
Dependabot bumps the pins.

## Checking by hand

- Neovim: `nvim --headless "+qa"` prints nothing, and opening a file of the language you
  touched shows no error in `:messages`.
- No test starts a language server, runs a formatter, stops at a breakpoint or builds LaTeX:
  after changing one, or after `macos/update.sh`, try it on a real file.
- Anything that needs a UI (LSP attach, Snacks, which-key, DAP) is checked in a real
  terminal: a Lua probe that waits with `vim.defer_fn`, writes what it sees to a file and quits,
  run as `sleep 30 | script -q /dev/null nvim -c "luafile probe.lua"` (the `sleep` keeps stdin
  open). Work in a scratch project, always point `XDG_STATE_HOME` at a scratch folder (sessions,
  `:trust`), and stop only the processes you started, never with a broad `pkill`.
- Typed behaviour (autosnippets, completion, the `:` line): the probe feeds keys with
  `nvim_feedkeys(keys, "t", false)` one step at a time, waits with `vim.defer_fn` and records
  the line or the mode; text set with the API triggers nothing. `E1568` (no answer to a DSR
  request) in a probe's `:messages` comes from `script`.
- Health: `nvim --headless <file> -c 'checkhealth <names>' -c 'w! out.txt' -c 'qa!'`, then look
  for `ERROR` and `WARNING`; load lazy plugins first (`require("lazy").load`) or their checks
  are skipped. Snacks errors there are not real (see [core](core.md)).
- Scripts: `bash -n macos/install.sh macos/lib.sh macos/*/*.sh` and `shfmt -d` on what you
  changed; Lua through `stylua --check .` run from `config/nvim` (from a subfolder it misses
  `stylua.toml` and reports false diffs).
- Markdown: `rumdl check <files> --config config/rumdl/rumdl.toml`; it lets some long prose
  lines through, so also look for lines over 100 columns outside tables and code blocks.
