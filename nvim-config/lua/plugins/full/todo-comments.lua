return {
  "folke/todo-comments.nvim",
  dependencies = { "nvim-lua/plenary.nvim" },
  event = { "BufReadPost", "BufNewFile", "BufWritePost" },
  keys = {
    {
      "[t",
      function()
        require("todo-comments").jump_prev()
      end,
      desc = "Previous todo comment",
    },
    {
      "]t",
      function()
        require("todo-comments").jump_next()
      end,
      desc = "Next todo comment",
    },
  },
  opts = {
    signs = false,
    -- also match `TODO :` like the default highlight.pattern does
    search = {
      pattern = [[\b(KEYWORDS)\s*:]],
    },
  },
}
