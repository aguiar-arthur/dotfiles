# Markdown

Markdown files: rendering in the buffer, the pandoc preview and linting with rumdl. Its
relationships are in [map](map.md).

## How it works

render-markdown.nvim draws headings, tables, code blocks and checkboxes; the cursor's line and
insert mode show the raw text. `<leader>um` turns it off, and so does a review (see [git](git.md)).
`.mdc` files are Markdown. `,p` builds an HTML page with pandoc (math as MathML, images embedded,
HTML rendered), opens it in the browser and rebuilds it on save.

marksman completes and follows links (`gd`, `grr`), also `[[wiki links]]`.

rumdl lints as you type and formats on save only under a `.rumdl.toml` or `.markdownlint.*`.

An `OptionSet` autocmd re-applies `conceallevel` after `<leader>uc`, since render-markdown sets it
on every redraw. mini.pairs leaves the backtick alone; the ftplugin's pair does not fire next to
another backtick, so fences still type.

## Pitfalls

- Snacks' scroll animation breaks tables in render-markdown; the ftplugin turns it off in Markdown.

## Checks

`tests/keys.lua` (`,p`, the backtick pair); full: `test_markdown` in `tests/markdown.sh`; the
repository's own Markdown: quick `rumdl`.

## Changing it

- **A lint rule**: `config/rumdl/rumdl.toml`; then `rumdl check . --config
  config/rumdl/rumdl.toml` on the repository, which follows the same rules.
- **Preview look**: the CSS at the top of `markdown/preview.lua`, Dracula colors in dark mode.
