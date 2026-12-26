test_markdown() {
  printf -- '- [ ] task\n' >"$PROJ/note.md"
  : >"$PROJ/.marksman.toml"
  : >"$PROJ/.rumdl.toml"
  start_nvim "$PROJ" note.md
  wait_for 'package.loaded["render-markdown"] and 1 or 0' 1 30
  keys Space u c
  probe "<leader>uc re-applies the conceal level to render-markdown" 'require("render-markdown.state").config.win_options.conceallevel.rendered' 0
  keys Space u c
  probe "<leader>uc restores it" 'require("render-markdown.state").config.win_options.conceallevel.rendered' 2
  if have rumdl; then
    probe "rumdl attaches to Markdown" "$(clients rumdl)" 1 30
  else
    skip "rumdl attaches to Markdown" "rumdl not installed"
  fi
  if mason marksman; then
    probe "marksman attaches to Markdown" "$(clients marksman)" 1 60
  else
    skip "marksman attaches to Markdown" "not installed by Mason"
  fi
  stop_nvim
}
