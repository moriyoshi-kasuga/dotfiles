-- lspconfig の on_attach（.js/.ts 保存の通知と :LspMigrateToSvelte5）を残すため、list にして並べる
local lspconfig = dofile(vim.api.nvim_get_runtime_file("lsp/svelte.lua", false)[1])

return {
  on_attach = {
    lspconfig.on_attach,
    function(_, bufnr)
      vim.keymap.set("n", "gR", function()
        require("config.util").lsp_locations_to_fzf(bufnr, "$/getFileReferences", vim.uri_from_bufnr(bufnr))
      end, { silent = true, desc = "File References", buffer = bufnr })
    end,
  },
}
