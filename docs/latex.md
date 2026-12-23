# LaTeX

Writing and building LaTeX: vimtex with latexmk, the system PDF viewer, and texlab. Its
relationships are in [map](map.md).

## How it works

vimtex compiles with latexmk and shows the PDF with macOS's `open` (vimtex's `general` viewer), in
whatever app opens PDFs. texlab gives completion (`\ref`, `\cite`), go to definition, symbols and
chktex diagnostics (vimtex's own completion and insert maps are off). Keys under `,l` are vimtex's.
`% !TEX program = lualatex` on the first line picks another engine. vimtex makes `.tex` LaTeX
(`g:tex_flavor`). There is no LaTeX code of our own.

`,ll` starts latexmk's continuous mode (rebuilds on save) until `,lk` or `,ll` again; errors open
vimtex's quickfix list. The PDF opens after the first successful build (`view_automatic`); `,lv`
opens it again, without SyncTeX (latexmk writes none): no jump to the cursor's line, no click
back. A SyncTeX viewer goes through `vimtex_view_method` and that app's preferences.

The PDF is written next to the main file; every auxiliary file (aux, log, bbl) goes to a folder
per project under Neovim's cache (`dotfiles/lang/latex.lua`), so a project holds only its sources and
its PDF. texlab does not read that folder. A project's `latexmkrc` wins over `~/.latexmkrc`.
`,lb` builds once, opens the PDF when the build succeeds and reports a failure
(`dotfiles/lang/latex.lua`). texlab's chktex skips warnings 1, 8, 12, 13 and 36 (style noise in
correct prose); `$` closes itself. Folds follow the preamble and sections. Treesitter highlight is
off (vimtex's syntax and conceal). No hard wrap, also where an `.editorconfig` sets `textwidth`.
Formatting only with `<leader>lf` (latexindent). Snippets are friendly-snippets' and ours in
`snippets/tex.json` (math: `mk`, `dm`, `frac`, `sum`, `int`, `env`, …).

## Pitfalls

- latexindent needs `-l` to read a project's `.latexindent.yaml`, which it looks for in Neovim's
  working directory, and `-g /dev/null` so no `indent.log` is left there.
- Full tests start Neovim with `view_automatic` off and the build and view events recorded in
  `start_nvim`, so a test build never opens the PDF.

## Checks

`tests/keys.lua` (`,l` names, no hard wrap), `tests/files.lua` (latexindent, the
auxiliary folder); full: `test_tex` in `tests/tex.sh` (a real abnTeX2 build with
`,ll`: the PDF beside the source, nothing else).

## Changing it

- **A vimtex option**: `init` in `tex.lua` (vimtex reads `g:` variables before it loads).
