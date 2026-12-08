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
    {
      ",t",
      function()
        require("todo-comments.fzf").todo()
      end,
      desc = "Todo",
    },
    {
      ",T",
      function()
        require("todo-comments.fzf").todo({ keywords = { "TODO", "FIX", "FIXME" } })
      end,
      desc = "Todo/Fix/Fixme",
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
