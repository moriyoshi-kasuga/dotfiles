return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-mini/mini.icons" },
    ft = "markdown",
    ---@module 'render-markdown'
    ---@type render.md.UserConfig
    opts = {
      -- insert mode では生の markdown を見せ、表の桁揃えなどで編集位置がずれないようにする
      render_modes = { "n", "c", "t" },
      sign = {
        enabled = false,
      },
      heading = {
        width = "block",
        sign = false,
        icons = {},
      },
      code = {
        sign = false,
        width = "block",
        border = "thin",
        min_width = 40,
      },
      checkbox = {
        enabled = false,
      },
      html = {
        comment = {
          conceal = false,
        },
      },
    },
  },
  { "jannis-baum/vivify.vim", ft = "markdown" },
}
