-- jdtls itself is started by vim.lsp.enable in lsp.lua and configured in
-- after/lsp/jdtls.lua. nvim-jdtls adds what jdtls needs beyond plain LSP:
-- extendedClientCapabilities (its lsp/jdtls.lua), opening jdt:// and .class
-- buffers, and the client-side commands behind refactoring code actions.
-- lazy.nvim's FileType handler runs before the one vim.lsp.enable creates,
-- so the plugin is on the runtimepath before the jdtls config is resolved.
return {
  {
    "mfussenegger/nvim-jdtls",
    ft = "java",
  },
}
