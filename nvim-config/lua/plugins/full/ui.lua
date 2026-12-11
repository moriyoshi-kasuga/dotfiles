return {
  {
    "j-hui/fidget.nvim",
    event = "LspAttach",
    opts = {
      notification = {
        override_vim_notify = true,
        history_size = 64,
      },
      progress = {
        poll_rate = 0,
      },
    },
    keys = {
      {
        "<leader>sna",
        "<cmd>Fidget history<cr>",
        desc = "Notification History",
      },
      {
        "<leader>snd",
        "<cmd>Fidget clear<cr>",
        desc = "Dismiss All Notification",
      },
    },
  },
  {
    "nvim-mini/mini.icons",
    opts = {},
    lazy = true,
    specs = {
      { "nvim-tree/nvim-web-devicons", enabled = false, optional = true },
    },
    init = function()
      package.preload["nvim-web-devicons"] = function()
        require("mini.icons").mock_nvim_web_devicons()
        return package.loaded["nvim-web-devicons"]
      end
    end,
  },
}
