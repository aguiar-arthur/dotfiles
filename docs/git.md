# Git

Hunks in the buffer, lazygit, and codediff reviews: the working tree, the staged changes, any
branch, a pull request, two revisions, a file's or a line's history. Its relationships are in
[map](map.md).

## Language

- **hunk**: a changed block, marked by gitsigns in the status column.
- **review**: a codediff tab (`:CodeDiff` in any form: `<leader>gD`, `gC`, `gV`, `gd`, `gh`,
  `gL`, Enter in `gP`, a `<leader>gv` key, Enter in the log picker). `review.is()` reads the tab
  variable `review`; the tab line shows `review.title`.
- **real side**: the side of a review that is the working file. Only a review against the working
  tree has one (including `<base>...`); commits, staged changes and a pull request show two
  read-only copies with no filetype and no language server.
- **aligned view**: what stays off while a review or native diff is open, because it adds or hides
  rows on the real side only: code lens, diagnostics' virtual lines, render-markdown, the context
  float, the path winbar.
- **editing tab**: the tab just before a review, where files opened from the review go.
- **base branch**: `origin/HEAD`, else `origin/main`, else `origin/master`.

## How it works

Everything git is under `<leader>g`: gitsigns for the file's hunks and blame, lazygit to commit,
push, switch branches and stash, pickers to jump, codediff for every side by side view.
`<leader>gv` compares with something else (a branch, typed revisions, commit by commit, gitsigns'
marks against the fork point). `gP` lists pull requests through `gh`: Enter reviews, `C-e` / `C-o`
are Snacks' actions. codediff's diff library comes with its lazy.nvim `build` step.

### codediff

We use its options, `:CodeDiff`, its `User` events, its public API (`get_session`, `select_file`,
`jump_to`) and `:tabclose`. Where the API has nothing, only `dotfiles/git/session.lua` calls its
modules (file list, selected file, revisions, the other side's line, the list's cursor, redraw,
filter, the default row, the pull request fetch); each use has a case in `tests/git_*.lua` that
opens a real review.

`setup()` sets the tab variable `review` on `CodeDiffOpen` and clears it on `CodeDiffClose`; the
same events turn the aligned view on and off. `<leader>uC` / `<leader>um` only warn during a
review. `CodeDiffOpen` closes any other review. A key labels its review through `review.expect`
before `:CodeDiff`; a typed `:CodeDiff` is labelled from the `:` history, and `:CodeDiff pr <N>`
is a pull request review. The label is also state: `<base>...` is a branch with its work not
committed and `<base>...HEAD` its commits (`review.compared`), titled `branch ↔ <base>` and
`commits ↔ <base>`. Reviews with a file list open with the cursor on the new side.

### Tabs and picks

Files open in the editing tab, as codediff's `gf` does: the pickers' `confirm` (`jump.pick_win`)
targets that tab's file window (a `-tabnew` when there is none), so a pick never replaces a side
or a terminal; a pick in the file the window already shows stays there. `gt` / `gT` switch.
`<leader>gq` closes the review from either tab. `<leader>bd` closes a review, and only warns on a
file a review shows; `<leader>bo` / `<leader>bD` only warn while a review is open.

Snacks' log pickers confirm with `log.commit`: a commit against its parent (the empty tree for the
first), two picked with `Tab` against each other, `C-e` against the working tree. `git_log_file` and
`git_log_line` keep it too. A file's and a line's history are `:CodeDiff history`. `gvb` / `gvf`
give `git_branches` a `confirm` (its own checks out).

### In a review

- Every codediff key is under `<leader>g` (conflicts: `gm` plus codediff's letters), so `gc`, `t`,
  `-`, `gd`, `K` and edits work on the real side. Hunks there are gitsigns' (codediff's stage and
  discard are off); in a review of staged changes codediff's `<leader>gu` unstages. `ih` selects a
  hunk on both sides.
- The sides never wrap, nor the git pickers' diff preview (`git_layout`: list on top, diff below).
  Both sides number lines absolutely (`relativenumber` off, kept by `<leader>uL`).
- `<leader>op` toggles the file list (buffer-local `toggle_explorer`).
- A review of a branch counts in the tab line the commits ahead (`↑`) and the files not committed
  (`●`), and dots the latter in the list (`git/pending.lua`: read again on open, on a file picked,
  a write, `FocusGained` and `TermLeave`).
- The file list is a tree (`i` flips it) and hides lockfiles, `*.min.*`, `*.snap`
  (`explorer.file_filter`); check a changed lockfile with `<leader>gg` or `git diff`.
- Files read: a file counts once you leave it or press `]u`; the tab line shows the tally, added
  and removed lines and a five-cell bar. The list dims and checks a read file and shows `✗N` for a
  loaded buffer with N errors (`explorer.file_row`). `dotfiles/git/read.lua` keeps the two sides'
  blobs of each read file (last five per file, per repository, in memory), so a file stays read
  while its diff is the same. `<leader>gx` hides read files through codediff's filter.
- `]u` marks the file read and selects the next unread one; on the last it completes the review.
- Each side has a bar (`git/bars.lua`): what it is (`fork point of origin/main @ abc1234`, `working
  tree`, `staged`, a commit), the function around the cursor (real side only) and the hunk number.
- Unchanged code folds on both sides (`compact`; `<leader>gz` unfolds). `git/folds.lua` opens the
  other side's fold on `CursorMoved` with its cursor on the matching line, and on `WinScrolled`
  realigns the sides with `:syncbind`.
- `<leader>gH` lists every hunk (`git diff` over the review's revisions, listed files only) with a
  preview; a block of git's with unchanged lines inside is one hunk per change, as codediff counts
  them, and an untracked file is one hunk. Enter jumps with `jump_to`, then `zv` and `zz`.
- A new or deleted file shows one side, with no changes for codediff: `Space a h` sends the whole
  file (`session.single`), cut at 400 lines.
- `+` / `-` gutter signs and colored line numbers mark changed rows. `<leader>gw` ignores
  whitespace from the next file rendered.

### Space g V

Opens on the local base at once and fetches the base branch; if the fork point moved, a notice
says to press it again. Pressed in its own review it switches to the commits only
(`origin/main...HEAD`, the new side's bar says `HEAD @ abc1234`), and back; when the review's base
is no longer the fork point, it reviews the work against the new one instead. It passes `-C` with
the file's repository. A review against the working tree (`gV`, `gD`) loads the listed files not open
(`git/preload.lua`, one per loop, at most 60, unlisted) so `✗N` covers the branch; they are unloaded
when the review closes or is replaced by a review of commits, unless opened or changed.
`<leader>aV` asks Claude about the branch with the base, fork point and the `git diff` command.

### Pull requests

`<leader>gn` lists the ones waiting on your review. Enter in `gP` uses codediff's fetch
(`reviewed.lua`), from the remote whose URL is the item's repository (else `origin`), with head and
base from GitHub's merge ref, else `refs/pull/<N>/head` and the target branch, else the remote's
default branch. The review is the fork point against that head, on commit ids. When `gh`'s head
differs (the merge ref lags a push), a notice says the last push is missing. The fetch gives up
after 15 s. A complete review records its head and fork point in `refs/pr-review/<N>/reviewed`
and `reviewed-fork` (local, survive a force-push). `C-l` in `gP` shows only what changed since: the
diff of the two heads, or, when the fork point moved, `git merge-tree --merge-base` replays what
you read onto the new fork point and compares with the new head.

## Pitfalls

- Anything that adds or hides a row on the real side misaligns the sides; check a new such
  feature with the aligned view. `aligned.on` loads nvim-lspconfig first, so lenses do not turn on
  in the middle of a review.
- Snacks' `gh_actions` and `gh_diff` fail on an empty list: `C-e` / `C-o` go through `pr.menu` and
  `pr.hunks`.
- A buffer being deleted fires `DiagnosticChanged` under textlock: redraw on the next loop.
- A new or deleted file has one side: walk `session.windows` with `pairs`, never `ipairs`.
- `:diffthis` fires no `OptionSet`: `watch_diff` listens to `DiffUpdated` and `WinClosed`.
- A picker with one result and `auto_confirm` never opens: `jump.pick_win` moves the focus itself
  when `not picker.shown`.
- `gf` from a read-only side opens the working file at the same line number, which may differ.
- gitsigns' buffer-local `]c` / `[c` ask codediff first (`next_hunk`), then fall back to Vim's in a
  `:diffthis` window.
- codediff cannot diff against the index: `<leader>gd` is against HEAD, the index is `<leader>gD`.
- `<leader>gO` on a side opens that side's commit and line on `origin` (gitbrowse would read the
  `codediff://` name).
- `<leader>gV` reads the base branch in the current file's repository, else the working directory.
- `:tabclose` on the last tab fails (E784): closing a lone review opens a tab first.
- The pickers' `confirm` must call `snacks.picker.actions.jump` directly, or actions like `tab`
  recurse.
- A new review fires `CodeDiffOpen` before the old one's `CodeDiffClose`: per-review state is kept
  per tab.
- Reviews open on commit ids, never our refs: codediff recomputes a review when a shown ref moves.
- A conflicting replay falls back to the two heads and says so.
- codediff empties both winbars on `BufWinEnter`, `BufEnter`, `WinEnter` and `FileType`; ours is
  set again on the same events.
- Inside `%{}` the drawn window is the current one and `g:statusline_winid` is unset; checks
  evaluate the real `winbar`.
- Every review closes before a session is saved (`PersistenceSavePre`).

## Checks

`tests/git_*.lua` (one per subject, sharing `git_lib.lua`), `toggles.lua`; full: `test_review`,
`test_pr_review`, `test_lazygit` and `test_review_debug` in `tests/git.sh`. `tests/nvim.sh` prints
what each check covers.

## Changing it

- **A git key**: gitsigns keys go in `git/signs.lua` (buffer-local), picker keys in the Snacks
  spec of `plugins/git.lua`, `:CodeDiff` keys and the keys inside a review in codediff's spec.
- **A new git subject**: a new file in `dotfiles/git/`; this module may grow (see `AGENTS.md`).
- **Review behaviour**: logic goes in the file of `dotfiles/git/` that holds its subject, with a
  case in the `tests/git_*.lua` of its subject. Prefer codediff's options, command and events; a
  codediff module is fine when it saves code, with a check that calls it for real.
