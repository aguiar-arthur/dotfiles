local T = dofile(vim.env.DOT .. "/tests/lib.lua")

T.case("code blocks", function()
  local org = require("dotfiles.org.blocks")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    "* Heading",
    "#+begin_src bash",
    "echo a",
    "#+END_SRC",
    "text",
    "#+BEGIN_SRC python",
    "print(1)",
  })
  T.eq("org: inside a block, its delimiters", { org.block(buf, 3) }, { 2, 4 })
  T.eq("org: on the begin line", { org.block(buf, 2) }, { 2, 4 })
  T.eq("org: on the end line", { org.block(buf, 4) }, { 2, 4 })
  T.eq("org: outside any block, none", { org.block(buf, 5) }, {})
  T.eq("org: above every block, none", { org.block(buf, 1) }, {})
  T.eq("org: a block never closed, none", { org.block(buf, 7) }, {})
end)

T.case("running a block", function()
  local sent
  local org = require("dotfiles.org.run")
  T.stub(org, "run", function(from, to)
    sent = { from, to }
  end)
  vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(false, true))
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "#+begin_src bash", "a=1", "echo $a", "#+end_src" })
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  org.run_block()
  T.eq("org: ,be sends every line of the body to sniprun", sent, { 2, 3 })
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  org.run_block()
  T.eq("org: on the begin line the range starts there", sent, { 1, 3 })
end)

T.case("a block running with sniprun", function()
  local sent, answer, close, warned, resets = {}, nil, nil, nil, 0
  T.stub(package.loaded, "sniprun", {
    reset = function()
      resets = resets + 1
    end,
  })
  T.stub(package.loaded, "sniprun.api", {
    run_range = function(from, to)
      sent[#sent + 1] = { from, to }
    end,
    register_listener = function(f)
      answer = f
    end,
    register_closer = function(f)
      close = f
    end,
  })
  T.stub(vim, "notify", function(message)
    warned = message
  end)
  local snip = require("dotfiles.org.run")
  snip.setup()
  vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(false, true))
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "#+begin_src bash", "sleep 9", "#+end_src" })
  local ns = vim.api.nvim_create_namespace("dotfiles_snip")
  local function shown()
    local rows = {}
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })) do
      for _, line in ipairs(mark[4].virt_lines or {}) do
        rows[#rows + 1] = line[1][1]
      end
    end
    return rows
  end
  snip.run(2, 2)
  local first = shown()
  T.eq("org: under the block, a row of air and a mark that it is running", {
    first[1],
    first[2] and first[2]:find("running", 1, true) ~= nil,
  }, { "", true })
  vim.wait(250)
  T.eq("org: and the mark turns", shown()[2] ~= first[2], true)
  snip.run(2, 2)
  T.eq("org: a second block waits its turn, and is told so", {
    #sent,
    warned and warned:find("already running", 1, true) ~= nil,
  }, { 1, true })
  answer({ status = "ok", message = "out\nput\n\n" })
  T.eq("org: the answer takes the mark's place, air around it", shown(), { "", "out", "put", "" })
  vim.wait(250)
  T.eq("org: and stays", shown(), { "", "out", "put", "" })
  snip.run(2, 2)
  answer({ status = "ok", message = "" })
  T.eq("org: nothing printed, nothing left", shown(), {})
  close()
  T.eq("org: clearing with nothing running leaves sniprun alone", resets, 0)
  snip.run(2, 2)
  close()
  T.eq("org: clearing a running block stops sniprun", { shown(), resets }, { {}, 1 })
  warned = nil
  answer({ status = "error", message = "late" })
  T.eq("org: an answer with no block waiting is only shown", { shown(), warned }, { {}, "late" })
end)

T.case("the Org folder", function()
  local org = require("dotfiles.org.folder")
  local picked, warned = {}, nil
  T.stub(vim, "notify", function(message)
    warned = message
  end)
  T.stub(Snacks, "picker", {
    grep = function(opts)
      picked[#picked + 1] = opts
    end,
  })
  local here = T.dir({})
  T.stub(require("config.settings").org, "dir", here .. "/missing")
  org.pick("grep", { glob = "*.org" })
  T.eq("org: with no folder yet it picks nothing and says how", {
    #picked,
    warned and warned:find("Space n c", 1, true) ~= nil,
  }, { 0, true })
  require("config.settings").org.dir = here
  org.pick("grep", { glob = "*.org" })
  T.eq("org: with the folder it picks there", picked, { { glob = "*.org", cwd = here } })
end)

T.case("block jumps", function()
  local org = require("dotfiles.org.blocks")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_current_buf(buf)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    "* Heading",
    "#+begin_src bash",
    "echo a",
    "#+end_src",
    "  #+BEGIN_QUOTE",
    "said",
    "#+end_quote",
    "#+begin_example",
    "x",
    "#+end_example",
  })
  local function row()
    return vim.api.nvim_win_get_cursor(0)[1]
  end
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  org.jump_block(true)
  T.eq("org: ]k goes to the next block's begin line", row(), 2)
  org.jump_block(true)
  T.eq("org: also an indented, upper-case one", row(), 5)
  org.jump_block(false)
  T.eq("org: [k goes back", row(), 2)
  org.jump_block(true, 2)
  T.eq("org: a count skips blocks", row(), 8)
  org.jump_block(true)
  T.eq("org: past the last block it stays", row(), 8)
end)

T.case("math drawn in the text", function()
  vim.cmd.edit(vim.fn.tempname() .. ".org")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "* Heading",
    "In a line $E=mc^2$ and \\(a+b\\).",
    "",
    "\\[ \\int_0^1 x\\,dx \\]",
    "",
    "\\begin{equation}",
    "x=1",
    "\\end{equation}",
  })
  local found = {}
  Snacks.image.doc.find(0, function(matches)
    found = matches
  end)
  vim.wait(2000, function()
    return #found > 0
  end)
  T.eq("org: every formula is an image", #found, 4)
  T.eq("org: a formula is drawn by LaTeX", found[1] and found[1].lang, "latex")
end)

T.case("LaTeX header lines of an Org file", function()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].filetype = "org"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    "#+LATEX_HEADER: \\usepackage{physics, siunitx}",
    "#+latex_header_extra: \\usepackage[T1]{fontenc}",
    "#+LATEX_HEADER: \\newcommand{\\R}{\\mathbb{R}}",
    "text",
  })
  local packages, rest = require("dotfiles.org.math").split(buf)
  T.eq("org: packages of the header lines", packages, { "physics", "siunitx", "fontenc" })
  T.eq("org: other header lines", rest, { "\\newcommand{\\R}{\\mathbb{R}}" })
  require("dotfiles.org").setup_math()
  T.eq("org: Snacks reads the packages", Snacks.image.doc.get_packages(buf), packages)
  T.eq("org: Snacks reads the rest", Snacks.image.doc.get_header(buf), "\n" .. rest[1])
end)

T.case("a presentation draws its own formulas", function()
  require("dotfiles.org").setup_math()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].filetype = "org"
  Snacks.image.doc._attach(buf)
  T.eq("org: Snacks leaves a presentation buffer alone", vim.b[buf].snacks_image_attached, nil)
end)

T.case("the formula cache", function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir .. "/sub", "p")
  vim.fn.writefile({ "x" }, dir .. "/a.png")
  vim.fn.writefile({ "x" }, dir .. "/b-content.math.tex")
  T.eq("org: clearing removes every picture", require("dotfiles.org.math").clear_cache(dir), 2)
  T.eq("org: and leaves folders", vim.fn.isdirectory(dir .. "/sub"), 1)
  T.eq("org: and nothing else is there", vim.fn.glob(dir .. "/*.*", false, true), {})
end)

T.case("a formula becomes a picture", function()
  for _, tool in ipairs({ "pdflatex", "magick", "gs" }) do
    if vim.fn.executable(tool) == 0 then
      T.skip("org: a formula is rendered", tool .. " not installed")
      return
    end
  end
  vim.cmd.edit(vim.fn.tempname() .. ".org")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "#+LATEX_HEADER: \\usepackage{physics}",
    "A formula $\\qty(a+b)$ in the text.",
  })
  local found = {}
  Snacks.image.doc.find(0, function(matches)
    found = matches
  end)
  vim.wait(2000, function()
    return #found > 0
  end)
  local convert = Snacks.image.convert.convert({ src = found[1].src })
  convert:run()
  vim.wait(60000, function()
    return convert:done()
  end)
  T.eq("org: LaTeX and ImageMagick draw it, a header package included", convert:ready(), true)
  T.eq("org: into a picture", vim.fn.filereadable(convert.file), 1)
end)

T.done()
