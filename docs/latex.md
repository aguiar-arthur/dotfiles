# LaTeX

Writing and building LaTeX: vimtex with latexmk, the system PDF viewer, and texlab. Its
relationships are in [map](map.md).

## How it works

vimtex compiles with latexmk and shows the PDF with macOS's `open` (vimtex's `general` viewer), in
whatever app opens PDFs. texlab gives completion (`\ref`, `\cite`), go to definition, symbols and
chktex diagnostics (vimtex's own completion and insert maps are off). Keys under `,l` are vimtex's.
`% !TEX program = lualatex` on the first line picks another engine. There is no LaTeX code of our
own.

`,ll` starts latexmk's continuous mode (rebuilds on save) until `,lk` or `,ll` again; errors open
vimtex's quickfix list. The PDF opens after the first successful build (`view_automatic`); `,lv`
opens it again, without SyncTeX (no jump to the cursor's line, no click back). A SyncTeX viewer goes
through `vimtex_view_method` and that app's preferences.

Builds go to `build/` (texlab reads it too); a project's `latexmkrc` wins over `~/.latexmkrc`.
Folds follow the preamble and sections. Treesitter highlight is off (vimtex's syntax and conceal).
No hard wrap (`textwidth=0`). Formatting only with `<leader>lf` (latexindent). Snippets are
friendly-snippets'.

## Pitfalls

- Full tests start Neovim with `view_automatic` off and the build and view events recorded in
  `start_nvim`, so a test build never opens the PDF.

## Checks

`tests/keys.lua` (`,lw`, no hard wrap); full: `test_tex` in `tests/tex.sh` (a real abnTeX2 build
into `build/` with `,ll`).

## Changing it

- **A vimtex option**: `init` in `tex.lua` (vimtex reads `g:` variables before it loads).
