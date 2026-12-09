return {
  {
    "catppuccin/nvim",
    lazy = false,
    priority = 1000,
    name = "catppuccin",
    ---@type CatppuccinOptions
    opts = {
      -- Nix (modules/style/catppuccin.nix) が wrapper の環境変数で渡す
      flavour = vim.env.CATPPUCCIN_FLAVOR or "macchiato",
      compile = { enabled = true },
      term_colors = true,
      custom_highlights = function(colors)
        return {
          -- gitsigns と diagnostic はどちらも行番号の色で示す。
          -- 既定では delete と error が red、change と warn が yellow で重なるので、git 側の色相をずらす
          GitSignsChangeNr = { fg = colors.blue },
          GitSignsDeleteNr = { fg = colors.mauve },
          -- 現在行の行番号
          CursorLineNr = { link = "Constant" },
          -- render-markdown の表の罫線。既定の blue/lavender は本文より目立つので落とす
          RenderMarkdownTableHead = { fg = colors.overlay1 },
          RenderMarkdownTableRow = { fg = colors.surface2 },
        }
      end,
      lsp_styles = {
        underlines = {
          errors = { "undercurl" },
          hints = { "undercurl" },
          warnings = { "undercurl" },
          information = { "undercurl" },
        },
      },
    },
    config = function(_, opts)
      require("catppuccin").setup(opts)
      vim.cmd("colorscheme catppuccin-" .. opts.flavour)
    end,
  },
}
