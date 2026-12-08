---@diagnostic disable: assign-type-mismatch

-- vtsls does not enable inlay hints on its own; turn them on so
-- vim.lsp.inlay_hint.enable() in lsp.lua (which only toggles visibility)
-- actually has hints to show.
local ts_inlay_hints = {
  parameterNames = { enabled = "literals", suppressWhenArgumentMatchesName = true },
  parameterTypes = { enabled = true },
  variableTypes = { enabled = true, suppressWhenTypeMatchesName = true },
  propertyDeclarationTypes = { enabled = true },
  functionLikeReturnTypes = { enabled = true },
  enumMemberValues = { enabled = true },
}

-- Let vtsls see through .astro and .svelte imports from plain .ts/.js files, so
-- e.g. `gr` on an exported symbol also finds usages inside components.
-- The plugins ship inside astro/svelte-language-server; lang.node lays them out
-- under VTSLS_TS_PLUGINS_PATH.
local global_plugins = {}
local ts_plugins = vim.env.VTSLS_TS_PLUGINS_PATH
if ts_plugins and ts_plugins ~= "" then
  for _, name in ipairs({ "@astrojs/ts-plugin", "typescript-svelte-plugin" }) do
    table.insert(global_plugins, {
      name = name,
      location = ts_plugins,
      enableForWorkspaceTypeScriptVersions = true,
    })
  end
end

local ts_settings = {
  inlayHints = ts_inlay_hints,
  updateImportsOnFileMove = { enabled = "always" },
  suggest = { completeFunctionCalls = true },
}

return {
  settings = {
    typescript = ts_settings,
    javascript = ts_settings,
    vtsls = {
      enableMoveToFileCodeAction = true,
      autoUseWorkspaceTsdk = true,
      experimental = {
        maxInlayHintLength = 30,
        completion = { enableServerSideFuzzyMatch = true },
      },
      tsserver = { globalPlugins = global_plugins },
    },
  },
  on_attach = function(_, bufnr)
    local function map(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { silent = true, desc = desc, buffer = bufnr })
    end

    map("gR", function()
      require("config.util").lsp_locations_to_fzf(bufnr, "workspace/executeCommand", {
        command = "typescript.findAllFileReferences",
        arguments = { vim.uri_from_bufnr(bufnr) },
      })
    end, "File References")
  end,
}
