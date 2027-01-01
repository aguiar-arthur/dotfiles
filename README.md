<h1 align="center">dotfiles</h1>

<p align="center">
  <b>One command turns a fresh Mac into a Neovim IDE for code, LaTeX and Org notes,
  tested like a product.</b>
</p>

<p align="center">
  <a href="https://github.com/aguiar-arthur/dotfiles/actions/workflows/tests.yml"><img alt="Tests" src="https://github.com/aguiar-arthur/dotfiles/actions/workflows/tests.yml/badge.svg"></a>
  <img alt="Neovim 0.13+" src="https://img.shields.io/badge/Neovim-0.13%2B-57A143?logo=neovim&logoColor=white">
  <img alt="macOS" src="https://img.shields.io/badge/macOS-only-000000?logo=apple&logoColor=white">
  <img alt="Dracula" src="https://img.shields.io/badge/theme-Dracula-BD93F9">
  <a href="LICENSE"><img alt="MIT" src="https://img.shields.io/badge/license-MIT-50FA7B"></a>
</p>

| The file tree and the start screen | Pickers with a preview | Org files as slides, code that runs |
|---|---|---|
| ![The file tree beside the start screen's clock](docs/img/tree.png) | ![The file picker with a preview of the file under the cursor](docs/img/picker.png) | ![An Org file presented as slides, with a large title and Lua and bash blocks run on the slide](docs/img/slides.png) |

```sh
git clone https://github.com/aguiar-arthur/dotfiles.git ~/dotfiles && ~/dotfiles/macos/install.sh
```

## Why this one

| | |
|---|---|
| **Tested like software** | the checks drive a real Neovim in tmux: servers, debugger, a LaTeX build, a run on a fresh machine; every key is documented or a test fails |
| **Secure by default** | gitleaks, zizmor and ShellCheck on every push, actions pinned to a commit |
| **Never restyles other people's code** | format on save only where the project declares a style |
| **LaTeX** | `,ll` builds the PDF beside the source and keeps every auxiliary file out of the project, `,lt` and texlab move through the document, `,lv` opens the PDF in your default viewer |
| **Org mode** | notes, TODOs and an agenda in plain `.org` files, capture from anywhere with `Space n c`, and any file presented as slides with code that runs |
| **Clojure in one key** | `,cj` starts the REPL and connects; results appear next to the code |
| **Built for AI assistants** | `AGENTS.md` and one doc per context, so an agent changes it without breaking it |
| **Idempotent, part by part** | run it again and it only does what is missing; install only Neovim on a borrowed Mac |
| **Small on purpose** | about 40 plugins, each well tested and maintained, pinned in a lockfile you can roll back |

## What you get

- **Neovim**: the editor for everything: code in 17 languages with their servers, run, test and
  debug, git, LaTeX, Markdown, Org.
- **Starship** prompt, **zsh**, **tmux** and **Ghostty**, all in Dracula with
  JetBrains Mono Nerd Font.
- **Claude Code** set up for every project: preferences, secrets denied, a status line and a
  notification when it waits for you, plus a tmux session per project to run several at once.

Below: [install](#install), then [Neovim](#using-neovim), [LaTeX](#latex),
[Markdown](#markdown), [Org](#org) and the [shell and terminal](#shell-prompt-and-terminal),
then [troubleshooting](#troubleshooting) and [update](#update).
How each part works inside is in
[docs/](docs), one file per context (listed in [AGENTS.md](AGENTS.md#context-map)), which is
also what an AI assistant reads before changing it.

## Install

On a Mac with macOS and an internet connection; nothing else is needed beforehand.

1. **Clone the repository.** On a new Mac, `git` asks to install the Command Line Tools
   first: accept, wait for it to finish, then run the command again.

   ```sh
   git clone https://github.com/aguiar-arthur/dotfiles.git ~/dotfiles
   ```

2. **Run the installer.** It takes a while the first time (MacTeX alone is several GB) and
   asks for your password when Homebrew and MacTeX install.

   ```sh
   cd ~/dotfiles && macos/install.sh
   ```

   It runs the four parts below one after the other, and a failed part does not stop the
   others. Each part goes through its steps (Homebrew and the part's `Brewfile`, `link.sh`, and
   for Neovim the plugins at the versions in `lazy-lock.json`, the Mason servers, the parsers and
   the Portuguese spell file); a failed step does not stop the next. It ends with `Done.` or
   `Failed: <parts>`; fix the errors printed above and run it (or just that part) again. Running
   it again only does what is missing.

3. **Open Ghostty.** It reads `~/.config/ghostty/config.ghostty`: Dracula, JetBrains Mono Nerd
   Font, Homebrew on `PATH` and the Starship prompt.

4. **Open Neovim** (`nvim`) and run `:checkhealth` (see [Troubleshooting](#troubleshooting)).

### One part at a time

Neovim, terminal, tmux and apps install on their own, so a machine gets only what you want on it.

<details><summary>Details</summary>

| Part | Command | Installs and links |
|---|---|---|
| Neovim | `macos/nvim/install.sh` | Neovim, git, ripgrep, ast-grep, fd, tree-sitter, node, python, the formatters, pandoc, ImageMagick, lazygit, gh, Clojure and its tools, the Java server, MacTeX (no GUI), latexindent; `~/.config/nvim`, `~/.config/rumdl/rumdl.toml`, `~/.latexmkrc`; then the plugins, servers and parsers |
| Terminal | `macos/terminal/install.sh` | Starship, eza, fzf, zoxide, zsh-autosuggestions, zsh-syntax-highlighting, delta, Ghostty, JetBrains Mono Nerd Font; `~/.config/starship.toml`, `~/.config/ghostty/config.ghostty`, `~/.config/git/`, the `~/.zshrc` block |
| tmux | `macos/tmux/install.sh` | tmux, fzf, zoxide, lazygit, delta; `~/.config/tmux/tmux.conf` and `project.sh`, lazygit's Dracula `config.yml`; the whichkey-tmux plugin in `~/.config/tmux/plugins/` |
| Apps | `macos/apps/install.sh` | uv, ruby, rbenv, jq, mole, gitleaks, GrandPerspective, Claude Code and its `~/.claude/` setup, `~/.config/notify/notify.sh`; a fast key repeat |

On a machine whose shell and terminal are already set up and must stay as they are, run only
`macos/nvim/install.sh`, and `macos/tmux/install.sh` if you want tmux there too. Two things then
stay up to that machine: Homebrew on `PATH` (if Homebrew was just installed, it prints the line
to add) and a Nerd Font in the terminal for the icons. Running another part later adds it.

</details>

### What the `link.sh` files do

Each part's `link.sh` links its files into this repository, keeps what was there as
`<name>.bak.<timestamp>`, and adds one marked block to `~/.zshrc`; the rest of `~/.zshrc` stays
yours. The apps one sets up Claude Code for every project (see below), adding to your
`~/.claude/settings.json` without changing what you chose there, and makes held keys repeat fast in
every app (instead of the accent menu; type accents with the Option key or an accent layout). It
runs on its own after a `git pull`.
Details: [docs/install.md](docs/install.md).

## Using Neovim

`Space` is the leader key and `,` the local leader. `Space …` keys work in every file;
`, …` keys depend on the file type (run, test, debug, LaTeX, Clojure). Press either one and
wait: which-key lists every key that follows, so nothing has to be memorised.
`Space ?` lists the keys of the current buffer, and `Space f k` searches every key.

### First day

| Key | Does |
|---|---|
| `Space f f` / `Space f g` | find a file / search text in the project |
| `Space f r` / `Space b b` | recent files / open buffers |
| `Space o p` | file tree |
| `Space s` / `Space q` | save / quit |
| `gd` / `grr` / `K` | go to definition / references / documentation |
| `gra` / `grn` | code action / rename |
| `Space g g` | lazygit |
| `Q` | add or remove a cursor here, then edit at all of them; `Esc` clears them |
| `ZR` | restart Neovim with the same windows, such as after a config change |
| `,r` | run the file (Python, Lua, shell, zsh, JavaScript, C, C++, Java, Ruby, Rust) |
| `Space m m` | run the project's tests or build; errors go to a list (`]q` / `[q`) |

### What is in it

- **Several cursors**: `V`, a few lines and `Q` put one on each line, `zq*` one on every match of
  the word, `gQ` brings the last ones back.
- **Finding and moving**: one Snacks picker for files, text, symbols, git and more; flash,
  mini.ai and mini.surround to jump and edit by objects; grug-far to replace across the project,
  also by syntax; completion with blink.cmp (`Tab` walks a snippet's fields, `Enter` accepts).
- **Windows and terminals**: floating, bottom and side terminals that keep their history, and one
  session per folder, restored on start.
- **Code**: servers for Lua, Python, JavaScript, TypeScript, Java, C, C++, Rust, HTML, CSS, JSON,
  YAML, TOML, Bash, Markdown, LaTeX and Clojure. `,r` runs the file, `,t` runs tests (Neotest),
  `,d` debugs with a watch panel. `Space m m` runs the project's own tests or build (guessed from
  its `Makefile`, `package.json`, `Cargo.toml`, …, or `vim.g.project_command` in its `.nvim.lua`),
  `Space m c` changes the command and `Space m q` stops it.
- **Git**: gitsigns in the margin (`]c` / `[c` between hunks, `Space g s` stages one, `Space g b`
  blames the line), lazygit for everything else (`Space g g`), and pickers for the log, the changed
  files and pull requests (`Space g n` lists the ones waiting on your review), and every change
  side by side (`Space g D`).
- **Toggles and look**: `Space u` toggles spelling, wrap, diagnostics, format on save and more,
  each for every window. Dracula, a status line with the servers' progress, the
  path and the function under the cursor above each file (click a part to jump), a short trail
  when the cursor jumps (`Space u M` turns it off), a focus mode (`Space u z`), and no "Press
  ENTER" prompts (Neovim's `ui2`).

One behaviour to know:

- **Saving formats the file only in projects that declare that formatter's style** (a
  `stylua.toml`, `[tool.ruff]`, …), so other people's code is never restyled. Prettier runs a
  project's JavaScript, so it also needs a `.nvim.lua` approved with `:trust` next to its config.
  `Space l f` formats anywhere; `Space u f` turns format-on-save off.

### Clojure

Open a file of a `deps.edn`, `project.clj` or `bb.edn` (Babashka) project and press `,cj`: it
starts an nREPL in a terminal below and connects as soon as it is up. Results show next to the
code, completion also offers what the REPL knows, and failing tests are marked on their line.
`Tab` jumps between the two ends of a form, as `%` does. With `deps.edn`, the REPL includes your
`:dev` and `:test` aliases; set `vim.g.clojure_aliases` in a project's `.nvim.lua` for others.

## LaTeX

A build on demand and the PDF in your default viewer (Preview, unless you changed it).

1. Open the main file: `nvim main.tex`.
2. `,lb` builds once and opens the PDF when it succeeds. `,ll` starts the build instead (latexmk,
   continuous): from then on each save rebuilds the PDF, until `,ll` again or `,lk` stops it.
3. `,lv` opens the PDF with `open`, in the app macOS uses for PDFs. It also opens by itself after
   the first successful build.
4. `,le` lists errors and warnings; `Enter` on one goes to the line.

The PDF goes next to the main file; the auxiliary files (aux, log, bibliography) go to Neovim's
cache, so the project folder stays clean (`,lc` cleans it). For
another engine, put `% !TEX program = lualatex` on the first line. A `latexmkrc` inside a project
wins over the linked `~/.latexmkrc`. Spelling is in English and Portuguese: `]s` / `[s` move
between misspelled words, `z=` suggests, `zg` accepts a word everywhere.

## Markdown

`,p` builds an HTML preview with pandoc and opens it in the browser; every save rebuilds it.
`Space u m` turns the rendered view (headings, tables, checkboxes) on or off. In projects with a
`.rumdl.toml` or `.markdownlint.*`, rumdl underlines problems as you type and reformats on save;
any other `.md` file opens with no warnings.

## Org

Notes and tasks are `.org` files in `~/org` (change it with `org.dir` in
[`local.lua`](#per-machine-settings)), handled by nvim-orgmode. `Space n c` captures a TODO into
`~/org/inbox.org` (`e` instead of `t` puts an event in `calendar.org`), `Space n d` shows today,
the next 7 days, NEXT, WAIT, TODOs with no date and the notes waiting in the inbox, `Space n a`
opens the other agenda views, and `Space n f` / `Space n g` find and search the files. The agenda
floats: `Enter` opens an item, `q` or `Esc` closes it. `Space n y` shows the whole year: twelve
months with the dated days marked and listed below, weekly routines aside; `f` / `b` change the
year and `Enter` opens a day, or adds an event on an empty one. In an Org file `,` starts orgmode's
keys (`,t` tags, `,r` refile, `,$` archive into `~/org/archive/`, `cit` picks a task's state) and
`g?` lists them all.

`Space n s` writes a note on a subject: it asks which one (`Tab` completes) and adds a headline to
`~/org/notes/<subject>.org`. To link notes, `,ls` on a headline stores a link to it, `,li` inserts
it elsewhere, and `,lb` lists every note that links to the headline you are on. The links follow
the headline when it moves or is renamed.

`]k` / `[k` go to the next / previous block. `,be` runs the code block under the cursor (or the
selection), one at a time, with [sniprun](https://github.com/michaelb/sniprun) and shows its output
below it (Bash, Python, Clojure, Ruby, JavaScript, Rust and more, with the program installed; Lua
runs inside Neovim); `,bc` clears it. `,bw` writes the output in the file instead, under
`#+RESULTS:`.

`,p` (or `:OrgPresent`) presents the file as slides with
[org-present.nvim](https://github.com/aguiar-arthur/org-present.nvim): each top-level `*` headline
is a slide, with code that runs (`,be`), pictures and LaTeX math drawn in Ghostty, and text
elsewhere. `?` lists its keys; writing a deck, runners and colors: `:help org-present`.

## Shell, prompt and terminal

- **zsh**: `~/.zshrc` gets one marked block (`# >>> dotfiles >>>`) that sources
  `config/zsh/dotfiles.zsh`: Homebrew on `PATH`, Neovim as `EDITOR`, a shared 50,000-line history,
  `rbenv`'s Ruby when the apps part installed it, Tab completion, the Starship prompt, emacs keys,
  and two helpers: `path_report` lists `PATH` in order and `command_origin <name>…` says which
  program runs and whether Homebrew installed it.
  Everything else in `~/.zshrc` stays yours.
- **fzf** searches as you type: `Ctrl-r` the history, `Ctrl-t` a file, `Alt-c` a folder. Alt is
  the left Option; the right one still types accents and symbols.
- **Typing**: suggestions from your history appear in gray (`→` accepts), and a command that does
  not exist is red. `z name` jumps to a folder you have been in, `zi` picks one.
- **delta** shows git's diffs side by side, in lazygit too when it is wide (`n` / `N` next / previous
  file).
- **eza** lists files with icons: `ls`, `ll` (everything, with git status), `lt` (by date, newest
  last); `command ls` is the system's.
- **Starship**: folder, git, the project's language versions, how long the last command took and
  a failed command's status, as rounded pills in Dracula colors. A blank line separates prompts.
- **tmux** (its own part): a Dracula status bar, `Ctrl-h/j/k/l` across panes and Neovim's
  windows alike, lazygit and a scratch shell in popups, and
  [whichkey-tmux](https://github.com/aguiar-arthur/whichkey-tmux) showing the keys after the
  prefix. It works without the Neovim config; only leaving a Neovim pane with `Ctrl-h/j/k/l`
  needs it. `prefix P` lists the git repositories `z` knows (the terminal part's zsh teaches it
  each folder you `cd` into, so visit a project's root once) and opens or resumes a session for
  the one you pick.
- **Claude Code**, in every project: a short `~/.claude/CLAUDE.md` with your preferences, secrets
  denied, a status line (project, branch and files not committed, pull request, session name; then
  model, effort, context and plan limits used, lines changed) and a macOS notification when it waits
  for you (see the next item). `claude -w <name>` works in a git worktree of its own; the
  global git ignore keeps worktrees and local Claude files out of commits.
- **Notifications**: `~/.config/notify/notify.sh` shows a macOS notification for any agent or
  command: `echo 'Build done' | ~/.config/notify/notify.sh`, with `NOTIFY_APP=<name>` to say who
  is calling. Allow Script Editor in System Settings, Notifications.
- **Ghostty**: Dracula, JetBrains Mono Nerd Font (which the icons need), a light blur, the left
  Option as Alt; `config/ghostty/config.ghostty`. `present` opens a second window with the larger
  font of `config/ghostty/presentation.ghostty` on top, for talks. **latexmk** and **rumdl** have
  their own config in `config/` too.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `git clone` asks for the Command Line Tools | accept, wait for them, run the command again |
| The brew step says `mactex-no-gui` conflicts with `basictex` | `brew uninstall --cask basictex`, then run `macos/nvim/install.sh` again |
| basedpyright or debugpy stop starting after `brew upgrade` | `macos/nvim/install.sh` reinstalls them for the new Python (the quick tests name them) |
| A plugin update broke something | `git restore config/nvim/lazy-lock.json`, then `:Lazy restore` |
| A Neovim update warns `ui2 is off` | delete the `ui2` lines in `config/nvim/lua/config/options.lua` |
| No notification when Claude Code or `notify.sh` should send one | allow Script Editor in System Settings, Notifications, and check that no Focus is on |
| Icons show as boxes | the terminal needs a Nerd Font (the terminal part installs one) |
| Ghostty ignores the config | a non-empty `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty` wins: delete it |
| `:checkhealth snacks` errors in `nvim --headless` | not real; check in a real Neovim window |
| Something else is off | `nvim --headless "+qa"` must print nothing; `~/dotfiles/tests/nvim.sh` names what is broken ([docs/tests.md](docs/tests.md)); `macos/install.sh` installs only what is missing |

## On a machine that is not yours

Install only Neovim and leave nothing personal behind.

<details><summary>Details</summary>

Install the Neovim part only (`macos/nvim/install.sh`): it leaves the shell, the prompt and the
terminal untouched. Then:

- Do not put personal tokens or SSH keys there; log in with a short-lived, narrow token, or
  none, and run `gh auth logout` or delete it when you leave.
- Do not trust a `.nvim.lua` from a repository you did not write; `exrc` asks before running
  one, so answer no. clojure-lsp runs a project's build tool to read its classpath, so open
  Clojure files of repositories you did not write with care.
- Before running anything on a fresh clone, read `git log` for commits you do not recognise.
- When you leave, remove `~/.config/nvim`, `~/.local/share/nvim`, `~/.local/state/nvim` and
  `~/.cache/nvim`.

GitHub checks this repository on every push and every Monday: ShellCheck on the scripts,
gitleaks on the history and zizmor on the workflows.

</details>

## Update

Nothing updates itself: about once a month run `macos/update.sh`, read what it changed, and
commit it ([docs/install.md](docs/install.md#updating)). `ZR` restarts Neovim in the same
session, after a change to the config.

## Per-machine settings

`config/nvim/lua/config/local.lua` (untracked, read when present) returns a table merged
over `lua/config/settings.lua`, for example:

```lua
return { wrap = false, org = { dir = "~/Documents/org" } }
```

`Space f C` previews the themes and applies one until Neovim closes. To keep it, name it there:
`colorscheme = "everforest"` (soft green) or `"solarized-osaka"`; Dracula is the default. The
editor's colors follow the theme; the terminal, tmux and the prompt stay in Dracula.
A theme that asks for a transparent background gets it (`solarized-osaka` does);
`transparent = true` asks it of any theme.

For a single project, a `.nvim.lua` at its root ([docs/core.md](docs/core.md#per-project-settings)).

## Windows maintenance

Not part of the macOS setup. The scripts run on a stock Windows 11; for the complete result
they need PowerShell as Administrator, an internet connection, and WinDbg for reading blue
screen dumps, installed once with

```powershell
winget install Microsoft.WinDbg
```

The rest, and what each missing piece costs, is under Requirements in
[docs/windows.md](docs/windows.md#requirements). To find what is wrong with the PC, run in
PowerShell as Administrator

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\check-health.ps1
```

It checks drivers (including third-party kernel drivers that often cause blue screens),
hardware and Windows 11 compatibility, BIOS age, the registry, missing defaults (services,
runtimes, system programs), security and the last 30 days of blue screens and crashes, and
prints `OK`, `WARN` or `FAIL` for each. To gather the dumps and logs behind a problem, run

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\collect-diagnostics.ps1
```

It only reads and zips a report into `Documents\diagnostics`. With
WinDbg installed (`winget install Microsoft.WinDbg`), it also reads each blue screen's dump and
names the driver behind it. It also audits the software: junk programs, unsigned or oddly
placed processes, what starts on its own, browser extensions and Defender's findings, gathered
in `89_suspicious_summary.txt`. The ZIP holds computer and user names, serial numbers and crash
dumps: read it before sharing.

The others change the system, and each step asks `y`/`N` first. Run them the same way:

| Script | Does |
|---|---|
| `backup.ps1` | saves the program list and third-party drivers to `~\windows-backup`, creates a restore point, checks for a BitLocker recovery key |
| `update.ps1` | installs pending `winget` upgrades, Windows updates and Defender signatures |
| `repair.ps1` | removes services whose file is gone, repairs system files (DISM, SFC), resets Windows Update |
| `cleanup.ps1` | deletes old temp files, the Recycle Bin, update leftovers and old components |
| `clear-diagnostics.ps1` | deletes the saved reports, collections, monitor and repair logs |

Run `backup.ps1` before `update.ps1` or `repair.ps1`. Options and details are in
[docs/windows.md](docs/windows.md).

MIT, see [LICENSE](LICENSE).
