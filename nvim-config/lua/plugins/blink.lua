return {
  {
    "saghen/blink.cmp",
    version = "1.*",
    event = { "InsertEnter", "CmdLineEnter" },

    opts = {
      keymap = {
        preset = "default",

        ["<C-space>"] = { "show", "cancel" },
        ["<CR>"] = { "accept", "fallback" },
        ["<Up>"] = false,
        ["<Down>"] = false,
      },

      cmdline = {
        keymap = { preset = "cmdline" },
        sources = { "buffer", "cmdline" },
        completion = {
          menu = { auto_show = false },
          ghost_text = { enabled = false },
        },
      },

      completion = {
        accept = {
          auto_brackets = {
            enabled = false,
          },
        },
        menu = {
          scrolloff = 1,
          scrollbar = false,
        },

        documentation = {
          auto_show = true,
        },
      },

      signature = {
        enabled = true,

        window = {
          show_documentation = true,
        },
      },

      -- Default list of enabled providers defined so that you can extend it
      -- elsewhere in your config, without redefining it, due to `opts_extend`
      sources = {
        default = { "lsp", "path", "snippets", "buffer" },
        providers = {
          buffer = {
            max_items = 5,
            score_offset = 10,
          },
          lsp = {
            score_offset = 25,
          },
          path = {
            score_offset = 100,
          },
          snippets = {
            score_offset = 10,
            min_keyword_length = 2,
          },
        },
      },
    },
    opts_extend = { "sources.default" },
  },
}
