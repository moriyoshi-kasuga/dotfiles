return {
  settings = {
    Lua = {
      runtime = {
        version = "LuaJIT",
      },
      -- nvim-lspconfig の既定で有効になっている。"N references" の表示はいらない
      codeLens = {
        enable = false,
      },
      completion = {
        callSnippet = "Replace",
        showWord = "Disable",
      },
      doc = {
        privateName = { "^_" },
      },
      hint = {
        enable = true,
        setType = false,
        paramType = true,
        paramName = "Disable",
        semicolon = "Disable",
        arrayIndex = "Disable",
      },
      workspace = {
        checkThirdParty = false,
      },
      format = {
        enable = false,
      },
    },
  },
}
