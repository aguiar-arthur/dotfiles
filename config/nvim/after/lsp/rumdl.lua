-- why: without the project's own config, a .md opened just to read fills with warnings
return {
  root_markers = { require("dotfiles.format").markdown_markers },
  workspace_required = true,
}
