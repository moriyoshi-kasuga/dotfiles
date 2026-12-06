return {
  {
    "saghen/blink.cmp",
    version = "1.*",
    event = { "InsertEnter", "CmdLineEnter" },

    opts = {
      keymap = {
        -- set to 'none' to disable the 'default' preset
        preset = "none",

        ["<C-k>"] = { "show_signature", "hide_signature", "fallback" },
        ["<C-space>"] = { "show", "cancel" },
        ["<C-y>"] = { "select_and_accept", "fallback" },
        ["<CR>"] = { "accept", "fallback" },
        ["<Tab>"] = { "snippet_forward", "fallback" },
        ["<S-Tab>"] = { "snippet_backward", "fallback" },

        ["<C-p>"] = { "select_prev", "fallback_to_mappings" },
        ["<C-n>"] = { "select_next", "fallback_to_mappings" },

        ["<C-b>"] = { "scroll_documentation_up", "fallback" },
        ["<C-f>"] = { "scroll_documentation_down", "fallback" },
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
            fallbacks = { "buffer" },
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
