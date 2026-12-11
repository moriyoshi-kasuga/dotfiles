return {
  {
    "moriyoshi-kasuga/kiln.nvim",
    lazy = false,
    version = "*",
    opts = {
      kind = "tab",
      mappings = {
        common = {
          ["q"] = "close",
          ["gx"] = {
            function(ctx)
              -- a file line inside a commit also lists the commit, so files come first
              if #ctx.files > 0 then
                for _, f in ipairs(ctx.files) do
                  local cmd = { "gh", "browse", f.path }
                  if f.commit then
                    table.insert(cmd, "--commit=" .. f.commit)
                  end
                  vim.system(cmd, { cwd = ctx.root })
                end
                return
              end
              for _, c in ipairs(ctx.commits) do
                vim.system({ "gh", "browse", c.hash }, { cwd = ctx.root })
              end
            end,
            desc = "Browse files or commits on GitHub",
          },
          ["i"] = {
            function(ctx)
              local buf = vim.api.nvim_get_current_buf()
              vim.api.nvim_create_autocmd("CursorMoved", {
                buffer = buf,
                once = true,
                callback = function()
                  vim.cmd("normal! zt")
                end,
              })
              require("kiln.actions").next_expand(ctx)
            end,
          },
        },
      },
    },
    keys = {
      { "g.", ":Kiln git ", desc = "Kiln git" },
      { "<C-.>", "<cmd>Kiln<cr>", desc = "Kiln Status" },
      -- by Ctrl-;
      { "~", "<cmd>Kiln blame<cr>", desc = "Kiln Blame" },
      { "<leader>gl", "<cmd>Kiln log<cr>", desc = "Kiln Log" },
      { "<leader>gL", "<cmd>Kiln log --all<cr>", desc = "Kiln Log (All)" },
      { "<leader>gf", "<cmd>Kiln log -- %<cr>", desc = "Kiln File History" },
      { "<leader>gb", "<cmd>Kiln branch<cr>", desc = "Kiln Branches" },
      { "<leader>gc", "<cmd>Kiln commit<cr>", desc = "Kiln Commit" },
      { "<leader>gd", "<cmd>Kiln diffsplit<cr>", desc = "Kiln Diff Split (index)" },
      { "<leader>gD", "<cmd>Kiln diff origin/HEAD<cr>", desc = "Kiln Diff (like PR)" },
      { "<leader>go", "<cmd>Kiln output<cr>", desc = "Kiln Output" },
    },
  },
}
