# Prose

LaTeX (vimtex with latexmk, the system PDF viewer, texlab) and Markdown (rendering in the buffer,
the pandoc preview, rumdl). Its relationships are in [map](map.md).

## How it works

### LaTeX

vimtex compiles with latexmk and shows the PDF with macOS's `open` (vimtex's `general` viewer), in
whatever app opens PDFs. texlab gives completion (`\ref`, `\cite`), go to definition, symbols and
chktex diagnostics (vimtex's own completion and insert maps are off). Keys under `,l` are vimtex's.
`% !TEX program = lualatex` on the first line picks another engine. vimtex makes `.tex` LaTeX
(`g:tex_flavor`).

`,ll` starts latexmk's continuous mode (rebuilds on save) until `,lk` or `,ll` again; errors open
vimtex's quickfix list. The PDF opens after the first successful build (`view_automatic`); `,lv`
opens it again, without SyncTeX (latexmk writes none): no jump to the cursor's line, no click
back. A SyncTeX viewer goes through `vimtex_view_method` and that app's preferences.

The PDF is written next to the main file; every auxiliary file (aux, log, bbl) goes to a folder
per project under Neovim's cache (`dotfiles/latex.lua`), so a project holds only its sources and
its PDF. texlab does not read that folder. A project's `latexmkrc` wins over `~/.latexmkrc`.
`,lb` builds once, opens the PDF when the build succeeds and reports a failure
(`dotfiles/latex.lua`). texlab's chktex skips warnings 1, 8, 12, 13 and 36 (style noise in
correct prose); `$` closes itself. Folds follow the preamble and sections. Treesitter highlight is
off (vimtex's syntax and conceal). No hard wrap, also where an `.editorconfig` sets `textwidth`.
Formatting only with `<leader>lf` (latexindent). Snippets are friendly-snippets' and ours in
`snippets/tex.json` (math: `mk`, `dm`, `frac`, `sum`, `int`, `env`, …).

### Markdown

render-markdown.nvim draws headings, tables, code blocks and checkboxes; the cursor's line and
insert mode show the raw text. `<leader>um` turns it off.
`.mdc` files are Markdown. `,p` builds an HTML page with pandoc (math as MathML, images embedded,
HTML rendered), opens it in the browser and rebuilds it on save.

marksman completes and follows links (`gd`, `grr`), also `[[wiki links]]`.

rumdl starts only under a `.rumdl.toml` or `.markdownlint.*` (`after/lsp/rumdl.lua`): there it
lints as you type and formats on save; elsewhere a file opens with no warnings, and `<leader>lf`
still formats it.

An `OptionSet` autocmd re-applies `conceallevel` after `<leader>uc`, since render-markdown sets it
on every redraw. mini.pairs leaves the backtick alone; the ftplugin's pair does not fire next to
another backtick, so fences still type.

### Inline formulas and pictures

`Snacks.image` draws them in the buffer where the terminal can; `math.font_size` in `local.lua`
is their LaTeX size name. It needs ImageMagick for any picture and Ghostscript besides MacTeX for
formulas (all in the Brewfile).

## Pitfalls

- latexindent needs `-l` to read a project's `.latexindent.yaml`, which it looks for in Neovim's
  working directory, and `-g /dev/null` so no `indent.log` is left there.
- A new `render-markdown` setup turns rendering back on and fails on the wiped buffers the
  plugin still lists: keep the state and drop them first.
- Snacks' scroll animation breaks tables in render-markdown; the ftplugin turns it off in Markdown.

## Checks

LaTeX: `tests/keys.lua` (`,l` names, no hard wrap), `tests/files.lua` (latexindent, the
auxiliary folder). A real build is checked by hand: `,ll` leaves the PDF beside the source and
nothing else.

Markdown: `tests/keys.lua` (`,p`, the backtick pair), `tests/toggles.lua` (conceal with
rendering); the repository's own Markdown: `rumdl` in `tests/run.sh`.

## Changing it

- **A vimtex option**: `init` in `tex.lua` (vimtex reads `g:` variables before it loads).
- **A lint rule**: `config/rumdl/rumdl.toml`; then `rumdl check . --config
  config/rumdl/rumdl.toml` on the repository, which follows the same rules.
- **Preview look**: the CSS at the top of `markdown/preview.lua`, in the palette of the theme
  (see [core](core.md)); a new theme shows at the next save.
