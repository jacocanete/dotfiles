---@diagnostic disable: undefined-global
return {
  -- Fugitive: Git commands
  {
    "tpope/vim-fugitive",
    cmd = { "Git", "G", "Gwrite", "Gread", "Gvdiffsplit", "Gdiffsplit", "Gclog" },
    config = function()
      vim.api.nvim_create_autocmd("User", {
        pattern = "FugitiveIndex",
        callback = function(event)
          local opts = { buffer = event.buf }

          vim.keymap.set("n", "<leader>gp", "<cmd>Git push<cr>", vim.tbl_extend("force", opts, { desc = "git [p]ush" }))
          vim.keymap.set("n", "<leader>gP", "<cmd>Git pull<cr>", vim.tbl_extend("force", opts, { desc = "git [P]ull" }))
          vim.keymap.set(
            "n",
            "<leader>gf",
            "<cmd>Git fetch<cr>",
            vim.tbl_extend("force", opts, { desc = "git [f]etch" })
          )
          vim.keymap.set("n", "<leader>gl", "<cmd>Git log<cr>", vim.tbl_extend("force", opts, { desc = "git [l]og" }))
        end,
      })
    end,
    keys = {
      { "<leader>gs", "<cmd>Git<cr>", desc = "git [s]tatus" },
      { "<leader>gc", "<cmd>Git commit<cr>", desc = "git [c]ommit" },
      { "<leader>gh", "<cmd>Git log -- %<cr>", desc = "git [h]istory (file)" },
      { "<leader>gv", "<cmd>Gvdiffsplit<cr>", desc = "git [v]ertical diff" },
      { "<leader>gb", "<cmd>Git blame<cr>", desc = "git [b]lame" },
      { "<leader>gw", "<cmd>Gwrite<cr>", desc = "git [w]rite (stage file)" },
      { "<leader>gr", "<cmd>Gread<cr>", desc = "git [r]ead (revert buffer)" },
      { "<leader>gd", "<cmd>Git diff %<cr>", desc = "git [d]iff (file)" },
      { "<leader>gD", "<cmd>Git diff --staged %<cr>", desc = "git [D]iff staged (file)" },
    },
  },

  -- Gitsigns: git signs in the gutter + hunk operations
  {
    "lewis6991/gitsigns.nvim",
    opts = {
      attach_to_untracked = true,
      on_attach = function(bufnr)
        local gitsigns = require "gitsigns"

        local function map(mode, l, r, opts)
          opts = opts or {}
          opts.buffer = bufnr
          vim.keymap.set(mode, l, r, opts)
        end

        -- Navigation
        map("n", "]g", function()
          if vim.wo.diff then
            vim.cmd.normal { "]c", bang = true }
          else
            gitsigns.nav_hunk "next"
          end
        end, { desc = "Jump to next [g]it change" })

        map("n", "[g", function()
          if vim.wo.diff then
            vim.cmd.normal { "[c", bang = true }
          else
            gitsigns.nav_hunk "prev"
          end
        end, { desc = "Jump to previous [g]it change" })

        -- Actions (visual mode)
        map(
          "v",
          "<leader>hs",
          function() gitsigns.stage_hunk { vim.fn.line ".", vim.fn.line "v" } end,
          { desc = "git [s]tage hunk" }
        )
        map(
          "v",
          "<leader>hr",
          function() gitsigns.reset_hunk { vim.fn.line ".", vim.fn.line "v" } end,
          { desc = "git [r]eset hunk" }
        )

        -- Actions (normal mode)
        map("n", "<leader>hs", gitsigns.stage_hunk, { desc = "git [s]tage/unstage hunk" })
        map("n", "<leader>hr", gitsigns.reset_hunk, { desc = "git [r]eset hunk" })
        map("n", "<leader>hS", gitsigns.stage_buffer, { desc = "git [S]tage buffer" })
        map("n", "<leader>hR", gitsigns.reset_buffer, { desc = "git [R]eset buffer" })
        map("n", "<leader>hp", gitsigns.preview_hunk, { desc = "git [p]review hunk" })
        map("n", "<leader>hb", gitsigns.blame_line, { desc = "git [b]lame line" })
        map("n", "<leader>hd", gitsigns.diffthis, { desc = "git [d]iff against index" })

        -- Toggles (using Snacks toggle for consistent UI)
        Snacks.toggle({
          name = "Git Blame Line",
          get = function() return require("gitsigns.config").config.current_line_blame end,
          set = function() gitsigns.toggle_current_line_blame() end,
        }):map "<leader>tb"

        Snacks.toggle({
          name = "Git Show Deleted",
          get = function() return require("gitsigns.config").config.show_deleted end,
          set = function() gitsigns.toggle_deleted() end,
        }):map "<leader>tD"
      end,
    },
  },
}
