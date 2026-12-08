local M = {}

function M.attach(buf)
  local gs = require("gitsigns")
  local function m(mode, l, r, desc)
    vim.keymap.set(mode, l, r, { buffer = buf, silent = true, desc = desc })
  end
  local function hunk(lhs, direction)
    return function()
      if vim.wo.diff then
        vim.cmd.normal({ lhs, bang = true })
      elseif not (package.loaded.codediff and require("codediff")[direction .. "_hunk"]()) then
        gs.nav_hunk(direction)
      end
    end
  end
  m("n", "]c", hunk("]c", "next"), "Next git hunk")
  m("n", "[c", hunk("[c", "prev"), "Previous git hunk")
  m("n", "<leader>gs", gs.stage_hunk, "Stage/unstage hunk")
  m("x", "<leader>gs", function()
    gs.stage_hunk({ vim.fn.line("."), vim.fn.line("v") })
  end, "Stage hunk")
  m("n", "<leader>gr", gs.reset_hunk, "Reset hunk")
  m("x", "<leader>gr", function()
    gs.reset_hunk({ vim.fn.line("."), vim.fn.line("v") })
  end, "Reset hunk")
  m("n", "<leader>gS", gs.stage_buffer, "Stage buffer")
  m("n", "<leader>gR", gs.reset_buffer, "Reset buffer")
  m("n", "<leader>gp", gs.preview_hunk, "Preview hunk")
  m("n", "<leader>gb", function()
    gs.blame_line({ full = true })
  end, "Blame line")
  m("n", "<leader>gB", gs.blame, "Blame the whole file")
  m(
    "n",
    "<leader>gvs",
    require("dotfiles.git.compare").toggle_marks,
    "Toggle marks against the base branch"
  )
  m({ "o", "x" }, "ih", gs.select_hunk, "Select hunk")
end

return M
