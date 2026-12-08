return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    -- blink.cmp registers its capabilities through vim.lsp.config("*") when it
    -- loads, so it has to load before any server is enabled here.
    dependencies = {
      "saghen/blink.cmp",
    },
    config = function()
      -- Per-server settings (vtsls, astro, lua_ls, nixd, ...) live under after/lsp/*.lua
      -- and are merged in automatically; this file only handles cross-server setup.

      -- denols and vtsls coexist safely: lspconfig attaches denols only inside a
      -- deno.json/deno.lock project and makes vtsls stand down there, so enabling
      -- both gives correct LSP in deno and npm trees without double-attaching.

      -- Each host only has the servers of the lang.* modules it imports.
      -- vim.lsp.enable does not start a server whose cmd is not executable
      -- (it only logs that to lsp.log), so all of them can be enabled here.
      vim.lsp.enable({
        "svelte",
        "vtsls",
        "denols",
        "astro",
        "tailwindcss",
        "eslint",

        "clangd",
        "ty",
        "ruff",
        "nixd",
        "lua_ls",
        "hls",

        "bashls",
        "jsonls",
        "taplo",
        "just",
        "asm_lsp",
        "gopls",
        "buf_ls",
        "elmls",
        "tinymist",

        -- vscode-html-language-server
        "html",
        -- vscode-css-language-server
        "cssls",
      })

      -- Configure diagnostics
      vim.diagnostic.config({
        -- カーソル行だけ virtual_lines で全文を出し、ほかの行は virtual_text にする
        virtual_text = { current_line = false },
        virtual_lines = { current_line = true },
        severity_sort = true,
        -- signcolumn は出さず、行番号の色で severity を示す
        signs = {
          numhl = {
            [vim.diagnostic.severity.ERROR] = "DiagnosticError",
            [vim.diagnostic.severity.WARN] = "DiagnosticWarn",
            [vim.diagnostic.severity.INFO] = "DiagnosticInfo",
            [vim.diagnostic.severity.HINT] = "DiagnosticHint",
          },
        },
        float = {
          source = "if_many",
          header = "",
          prefix = "",
        },
      })

      -- toggle keymap is provided by Snacks.toggle.inlay_hints() (<leader>uh)
      vim.lsp.inlay_hint.enable(true)
      -- 0.12 の code lens は既定で無効。toggle は Snacks (<leader>ul)
      vim.lsp.codelens.enable(true)
    end,

    -- stylua: ignore
    keys = {
      { "gk", function() vim.lsp.buf.signature_help() end, desc = "Signature Help" },
      { "gl", function() vim.lsp.codelens.run() end, desc = "CodeLens" },
      { "<leader>cd", function() vim.diagnostic.open_float() end, desc = "Line Diagnostics" },
      { "<leader>cr", function() vim.lsp.buf.rename() end, desc = "Rename" },
    },
  },
}
