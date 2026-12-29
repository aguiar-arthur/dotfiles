# Org

Notes, tasks, the agenda and slides in Org files with nvim-orgmode. Its relationships are in
[map](map.md).

## How it works

nvim-orgmode loads on an `.org` file, `:Org` or a `<leader>n` key. The
agenda reads the globs of `settings.org.agenda` in `settings.org.dir` (`~/org`), so archives and
slides stay out of it; a capture with no other target goes to `inbox.org` there, and the first
capture asks to create a missing file.

- Capture templates: `t` task, `d` task on a date, `e` event (`calendar.org`), `n` note, `i` idea
  (`ideas.org`), `j` journal (`journal.org`, by date), all in the Org folder.
- `<leader>na` agenda, `<leader>nd` dashboard, `<leader>nc` capture (orgmode's global keys are off;
  these call its actions), `<leader>nf` / `<leader>ng` find and grep the Org folder with Snacks.
- Knowledge notes are headlines in one file per subject under `notes/`. `<leader>ns` asks the
  subject (Tab completes the existing ones, a `/` makes a subfolder) and captures into it
  (`dotfiles/org/notes.lua`).
- Links to a headline go by ID: `,ls` stores one, giving the headline an `ID` property, and `,li`
  inserts it. `,lb` lists the links to the ID of the headline at the cursor, else its parent's,
  else the file's (`dotfiles/org/links.lua`): a grep of the saved `.org` files, archive included.
- The dashboard (also `<leader>na` then `d`): today with what is overdue, the next 7 days, NEXT,
  WAIT, the TODOs with no date, and the Inbox: the top headlines of `inbox.org` with no state, so
  its match names every keyword. The agenda hides done tasks from their date, and its week starts
  today.
- The agenda and captures open in a float (`dotfiles/org/window.lua`). Enter closes the agenda and
  opens the item in the window under it; `q` or `<Esc>` closes. Block icons are `icons.AGENDA`.
- `<leader>ny` draws a year as a grid of months over the list of what is dated in it
  (`dotfiles/org/year.lua`): plain timestamps, ranges, SCHEDULED and DEADLINE of what is not done,
  with monthly and yearly repeats (`dotfiles/org/events.lua`, which follows the agenda's repeats).
  Weekly and daily repeats are left out. The current year opens on today. `f` / `b` / `.` change
  the year, the footer names the day at the cursor, and `<CR>` opens its event or, on an empty day,
  captures one into `calendar.org`. There is one calendar: opening it again goes back to it.
- Each category has a color, picked from its name among the theme's (`dotfiles/org/category.lua`):
  the agenda's category column (drawn on redraw, so it survives a re-render), and the year
  calendar's days and list, where the state and the tags are colored as in a file.
- State changes and notes go in a `LOGBOOK` drawer. The keywords have shortcuts, so `cit` opens a
  menu of states.
- Archiving moves a subtree to `archive/<file name>` in the Org folder: an `.org` file, so find and
  grep see it, outside the agenda's globs.
- which-key names orgmode's `,` groups (`dotfiles/org/keys.lua`); the global `,d` / `,t` group
  labels in `plugins/ui.lua` change with the file type.
- Inside an Org file orgmode's keys use `,` as their prefix (`mappings.prefix`); `g?` lists them.
- `]k` / `[k` go to the next / previous `#+begin_` line (`dotfiles/org/blocks.lua`, with a count, no
  wrap); orgmode moves only between headlines.
- Completion of tags, TODO keywords and links is orgmode's blink.cmp source, beside the defaults.
- Look: indented sections with hidden leading stars, hidden emphasis markers (`*bold*` shows bold),
  native LaTeX highlighting, `▾` for a folded headline. Keywords are TODO, NEXT, WAIT, DONE and
  CANCELED; `org_todo_keyword_faces` gives NEXT, WAIT and CANCELED a group each, colored in
  `theme.lua`.
- Colors are the theme's (`org` in `dotfiles/ui/theme.lua`): TODO red, green only for what is
  done; orgmode defines its groups as `default`, so ours win.
- `org` is a prose file type: spelling and conceal follow the global toggles (see [core](core.md)).
- Code blocks run with sniprun (orgmode has no babel execute): `,be` runs the `#+begin_src` block
  under the cursor (`dotfiles/org/run.lua` hands its body to sniprun's `run_range`), or the
  selection; the output shows as virtual lines below it, never written to the file. `,bw` runs the
  block and writes the output under `#+RESULTS:` instead, in place of the one before
  (`dotfiles/org/results.lua`); an error is only shown. `,bc` clears what is shown, and stops a
  block still running. sniprun only hands the answer back (`display = { "Api" }`), and
  `dotfiles/org/run.lua` draws it, with a turning mark while it waits. sniprun's binary is compiled
  with cargo (`rust` in the Brewfile) by its lazy.nvim `build` step. The interpreters are the ones
  on `PATH`, except Python, which is the venv's of the file's folder or else of the working
  directory (a presentation uses `python3`), and Lua, which runs inside Neovim (`Lua_nvim`: `vim.*`
  works, globals stay between blocks).
- `,p` presents the file with [org-present.nvim](https://github.com/aguiar-arthur/org-present.nvim),
  a plugin of our own (see AGENTS) with its own repository and tests; what it draws, its keys,
  options, runners, events and colors are in its `:help org-present`, loaded with any Org file. Here
  it is set to `org.present_width` columns with `org.present_margin` rows free above and below, its
  run and clear keys are `,be` / `,bc` (so inside a presentation they use its runners, not sniprun),
  and `theme.lua` sets the `OrgPresent*` groups whose color differs from the one it derives;
  ours win.
  `org.present_title_font` (the terminal's JetBrains Mono, from the terminal part's Brewfile) draws
  titles and headings large, as pictures made by `magick`; without that file, or where pictures do
  not show, they stay text. `org.present_math_scale` (1.5) draws display formulas and diagrams that
  much larger than the text; formulas in a line keep the text's size.
- Formulas in the text (`$…$`, `\(…\)`, `\[…\]`, `$$…$$`, `\begin{…}`) are drawn inline by
  `Snacks.image` where the terminal can, hiding their source with orgmode's `images` query, which
  also draws a link to a picture that has no description. Where it cannot, they stay text.
  `#+LATEX_HEADER:` lines are read too: `\usepackage` joins LaTeX's preamble, any other line
  follows it (`dotfiles/org/math.lua`). A diagram (`tikzpicture` and the like) is drawn in a
  small sans font, not in the formulas' style. The cursor's line shows its source. `,mc` clears
  the pictures Snacks made of formulas and draws the buffer's again.
  `snippets/org.json` has math snippets. A presentation is left alone: org-present draws its own.
  Size: `math.font_size` in `local.lua`, a LaTeX size name.
- orgmode builds its own `org` parser (not nvim-treesitter's); the install step `org` builds it
  with the C compiler and waits for it.

## Pitfalls

- `:SnipRun` over several lines ignores its range and runs the last visual selection, and a closed
  fold widens a one-line range into several: run a block through `sniprun.api.run_range`.
- sniprun's `Api` answers carry only status and message: one block runs at a time, and stopping one
  resets sniprun, or its late answer would be drawn as the next block's.
- With the cursor on `#+begin_src`, sniprun expects the range to start on that line; otherwise it
  drops the body's first line.
- An `images.scm` of ours in `queries/org/` replaces orgmode's instead of adding to it.
- A venv whose path has a space is not used: sniprun splits the interpreter at spaces.
- A `c++` block is colored as C: write `cpp`.
- sniprun's errors only reach `~/Library/Caches/sniprun/sniprun.log`.
- An `org.agenda` glob that reaches `archive/` brings archived tasks back.
- orgmode keeps the answer to a `%^{…}` prompt in a capture template's `target` and never asks
  again: a target that changes per capture needs a new template each time.
- `id:` links are looked up in the agenda's files: one to an archived headline does not open.
- A repeat of zero (`+0y`) never moves: whatever steps through repeats must stop on it. orgmode's
  own agenda does not.
- orgmode's keys that open an agenda item (`<CR>`, `<Tab>`) work inside the agenda's window or
  split it, which a float cannot: they stay off, and `<CR>` is ours.
- A relative `org_archive_location` is relative to the file, which puts `notes/` archives inside the
  agenda's globs: keep it absolute.
- A buffer's which-key label loses to a global group of the same key when which-key has not loaded
  yet: make the global label depend on the file type.
- A second `org` parser on the runtime path (from nvim-treesitter) conflicts with orgmode's: keep
  `org` out of `settings.parsers`.
- sniprun's build needs `cargo` when the plugin is installed; one installed without it has no
  binary until `:Lazy build sniprun`.
- `Snacks.image` reads a picture's size with ImageMagick (`magick`, in the Brewfile), even for a
  PNG; without it a slide's picture never shows.
- A slide's formulas need Ghostscript (`gs`, in the Brewfile) besides MacTeX: ImageMagick reads
  LaTeX's PDF with it and does not install it.
- The presentation snapshots the file when it starts: edits made meanwhile show on the next `,p`.
- Turning treesitter off (`<leader>uT`) leaves Org without highlighting; orgmode has no syntax
  fallback.

## Checks

`tests/org.lua` (the block under the cursor, what `,be` sends, what `,bw` writes, block languages,
pictures, the dashboard and its float, the year calendar, a missing folder, subject notes,
backlinks), `tests/install.lua` (the `org` step runs); full: `test_org` and `test_org_run` in
`tests/org.sh`. The plugin's own tests run in its repository; none here covers a presentation.

## Changing it

- **The folder**: `org = { dir = … }` in `local.lua`.
- **A folder in the agenda**: its glob in `org = { agenda = … }`.
- **Color for a block's language**: its parser in `settings.parsers`; a name that is not the file
  type's goes in `org_edit_src_filetype_map`.
- **A language for `,be`**: its interpreter on `PATH`; sniprun options go in its spec in
  `plugins/org.lua`.
- **A bigger font for a talk**: run `present` in a shell, which opens its own Ghostty window (see
  Install). The plugin follows whatever size its terminal has.
- **The slides' size**: `org = { present_width = …, present_margin = … }` in `local.lua`, passed
  to the plugin's `setup`; colors are the `OrgPresent*` groups in `dotfiles/ui/theme.lua`.
- **Formula size**: `org = { present_math_scale = … }` in `local.lua`; `1` is the text's size.
- **Large titles**: `org = { present_title_font = … }` in `local.lua`, a font file; `""` keeps
  titles as text.
- **The plugin itself**: change it in its repository, release, then `:Lazy update org-present.nvim`
  and commit the lockfile.
- **An orgmode option**: `opts` in `plugins/org.lua`; capture templates are
  `org_capture_templates`.
