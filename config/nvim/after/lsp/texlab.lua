return {
  settings = {
    texlab = {
      -- why: chktex's 1, 8, 12, 13 and 36 flag correct Portuguese and English prose
      chktex = { onOpenAndSave = true, additionalArgs = { "-n1", "-n8", "-n12", "-n13", "-n36" } },
    },
  },
}
