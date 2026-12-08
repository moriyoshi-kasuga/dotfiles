-- astro-language-server requires a TypeScript SDK path. Use the one bundled
-- with astro-language-server (exported via ASTRO_TSDK_PATH) rather than the
-- project's, which fails to load once the project moves to TypeScript 7.
local tsdk = vim.env.ASTRO_TSDK_PATH

if not tsdk or tsdk == "" then
  return {}
end

return {
  init_options = { typescript = { tsdk = tsdk } },
  on_attach = function(_, bufnr)
    vim.keymap.set("n", "gR", function()
      -- astro-language-server's file-references request is Volar-based.
      require("config.util").lsp_locations_to_fzf(
        bufnr,
        "volar/client/findFileReference",
        { textDocument = { uri = vim.uri_from_bufnr(bufnr) } }
      )
    end, { silent = true, desc = "File References", buffer = bufnr })
  end,
}
