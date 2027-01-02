# AGENTS.md

Personal dotfiles for macOS: Neovim, Starship, tmux and Ghostty, plus standalone
Windows scripts for a PC's health and upkeep. Keep them small: this is one person's setup, not a
product.

## Context map

Each context has one doc in `docs/` with what it is and how it works, its pitfalls as rules, its
tests, and recipes for common changes. Read the doc of the context a task touches before the
code; most tasks need one or two. The README is the user's guide, not needed to change code.

| Context | Doc | Owns |
|---|---|---|
| Core | [docs/core.md](docs/core.md) | startup, `settings.lua` / `local.lua` / `.nvim.lua`, options, global keys, autocmds, `<leader>u` toggles, treesitter, look, spell |
| Workspace | [docs/workspace.md](docs/workspace.md) | Snacks pickers, file tree, terminals, sessions, flash, mini.*, grug-far, completion, `<leader>cs`, git (gitsigns, lazygit) |
| Code | [docs/code.md](docs/code.md) | language servers, formatting and style markers, `,r` / `,t` / `,d`, Python |
| Prose | [docs/prose.md](docs/prose.md) | LaTeX (vimtex, texlab, latexmkrc, the PDF viewer), Markdown (render-markdown, `,p` preview, rumdl rules, marksman) |
| Org | [docs/org.md](docs/org.md) | nvim-orgmode: agenda, capture, the Org folder, its parser, `,be` code blocks, `,p` slides |
| Install | [docs/install.md](docs/install.md) | `macos/`, Mason / parser / spell installs, lockfile, zsh, Starship, tmux, Ghostty, Claude Code, notifications |
| Tests | [docs/tests.md](docs/tests.md) | `tests/`, where a new check goes, checking by hand |
| Care | [docs/care.md](docs/care.md) | `macos/health.sh` (the Mac's health report), `macos/cleanup.sh` (caches, leftovers, unused apps) |
| Windows | [docs/windows.md](docs/windows.md) | `windows/`: health verdict, data collection, updates, backup, repair, cleanup |

How the contexts depend on each other is in [docs/map.md](docs/map.md): a change to something in
its table also needs the downstream docs.

## Working on a task

1. Read the context's doc; its "Changing it" section has the steps for the usual changes.
2. Change the code and its check in `tests/` together; the doc only when how it works, a pitfall or
   a step of "Changing it" changes.
3. Run `tests/nvim.sh` (quick); run `full` when the doc's checks name a `full:` test you
   touched. Say plainly what you could not check (GUI, real language servers, LaTeX).

## Layout

```text
config/nvim/   Neovim >= 0.13: one spec per concern in lua/plugins/, our helpers in
               lua/dotfiles/, per-server settings in after/lsp/
config/        zsh, starship, tmux, rumdl, ghostty, lazygit, git, latex, claude, notify: one per program
macos/         install.sh runs the parts (nvim, terminal, tmux, apps); each has a Brewfile,
               install.sh and link.sh; lib.sh is what they share; update.sh updates it all,
               health.sh reports on the Mac and cleanup.sh frees it up
tests/         nvim.sh (quick, full, fresh) and its checks
windows/       health, updates, backup, repair, cleanup: standalone, never installed or tested
```

## Rules

- **No AI helpers in the editor**: no assistant, chat or AI completion plugin.
- **Simple first.** No flags, no tests beyond `tests/nvim.sh`, no CI beyond the security
  workflows and the quick tests. Install scripts check nothing about the machine: that is only
  `macos/health.sh` and `macos/cleanup.sh`, run by hand. A part of `macos/` runs on its own on a
  machine where the rest must stay untouched, so no script takes an argument. Scripts are
  idempotent, and every network step has a timeout or a failure path.
- **No comments that say what**, in any file. Names and `desc` / `:wk` labels say what; a reason
  goes in the commit message. A line that would look wrong without its reason may
  get one whole-line `-- why: …` (`# why: …`) comment above it, never trailing, never longer
  than a line. Exceptions: `#!` lines and text the code writes or matches.
- **macOS only**, no branches for other systems, except `windows/`.
- **English** in code, docs and commit messages; reply to the user in their language.
- **Dracula** everywhere (editor, prompt, terminal), including diff colors. It is the editor's
  default: another theme is a per-machine choice, and our colors come from it, never from a hex.
- **Every program goes in a Brewfile**, the one of the part that needs it.
- **Keys.** `<leader>` is for what works everywhere, `,` (the local leader) for what depends on
  the file type. A `,` key goes in its plugin's `keys` with `ft`, in `LspAttach` when it depends
  on the server, or in `after/ftplugin/`; never in an autocmd of our own. Every mapping has a
  `desc`.
- **Only proven plugins.** Prefer a built-in feature or a plugin already here. A new plugin
  (and what it pulls in) must be well tested: not archived, a commit in the last two years, at
  least 500 GitHub stars or part of a project that has them (neovim, nvim-treesitter,
  nvim-neotest, mason-org, mini.nvim), not a fork of a living project, and no replacement for
  Neovim's own `:` line or messages. The reference plugin of a language (vimtex) is
  the one exception. Check with
  `curl -s https://api.github.com/repos/<owner>/<repo>` (`stargazers_count`, `pushed_at`,
  `archived`, `fork`), and drop a plugin that stops meeting the rule. Code of our own is only for
  what no plugin does, and it gets a check in `tests/` in the same change (a bug fixed gets a
  check that fails without the fix); plugin defaults and plain settings need none.
- **Plugins of our own** (github.com/aguiar-arthur, such as org-present.nvim) are exempt from
  the star rule. Each lives in its own repository with its own tests and is pinned in
  `lazy-lock.json` like any other; a change to one is made and released there, then updated here.
  Their glue (keys, options, colors) stays in `lua/plugins/` and `theme.lua`.
- **Modules.** `lua/plugins/` only declares (repository, trigger, options, keys that call
  functions) and has no subfolders. Logic of our own goes in `lua/dotfiles/`: one file, or a
  folder of one file per subject once it needs two, whose `init.lua` only wires. Loading a
  module runs nothing. Downstream may require upstream along [docs/map.md](docs/map.md), never
  the reverse. Paths Neovim looks for (`after/lsp/`, `after/ftplugin/`) stay where they are.
- **Settings** a user may change live in `lua/config/settings.lua`; never run `:Lazy update` or
  `:Lazy sync` just to check something, they rewrite the committed `lazy-lock.json`.
- **Docs.** The README is the user's guide: header, install, "First day" (its only key table),
  one short section per module, troubleshooting. A `docs/<context>.md` holds only what the code
  and tests cannot say: what it is, how it works, pitfalls, which tests check it, how to change
  it. State each rule plainly: no story of why it is so, no history or log of what was tried (git
  has it), no lists of files, keys or checks. A
  fact two contexts share is a row in `docs/map.md`, nowhere else. A new context gets a doc and a
  row in the map only when it fits no existing one.

## Git

- Commit only when asked; messages in English, imperative, about the why.
- Do not stage or commit changes the user made by hand.
- For read-only inspection use `git --no-optional-locks status` / `diff`.
