return {
  "kylechui/nvim-surround",
  version = "^4.0.0",
  event = "VeryLazy",
  config = function()
    local config = require("nvim-surround.config")
    local opts = {
      surrounds = {
        ["g"] = {
          add = function()
            local result = config.get_input("Enter the Type name: ")
            if result then
              return { { result .. "<" }, { ">" } }
            end
          end,
          find = "[^=%s%<%>{}]+%b<>",
          delete = "^(.-%<)().-(%>)()$",
          change = {
            target = "^.-([%w_]+)()%<.-%>()()$",
            replacement = function()
              local result = config.get_input("Enter the Type name: ")
              if result then
                return { { result }, { "" } }
              end
            end,
          },
        },
      },
    }
    require("nvim-surround").setup(opts)
  end,
}
