local function manipulate(direction, mode)
  return function()
    require("dial.map").manipulate(direction, mode)
  end
end

return {
  "monaqa/dial.nvim",
  -- stylua: ignore
  keys = {
    { "<C-a>", manipulate("increment", "normal"), desc = "Increment" },
    { "<C-x>", manipulate("decrement", "normal"), desc = "Decrement" },
    { "g<C-a>", manipulate("increment", "gnormal"), desc = "Increment" },
    { "g<C-x>", manipulate("decrement", "gnormal"), desc = "Decrement" },
    { "<C-a>", manipulate("increment", "visual"), mode = "x", desc = "Increment" },
    { "<C-x>", manipulate("decrement", "visual"), mode = "x", desc = "Decrement" },
    { "g<C-a>", manipulate("increment", "gvisual"), mode = "x", desc = "Increment" },
    { "g<C-x>", manipulate("decrement", "gvisual"), mode = "x", desc = "Decrement" },
  },
  config = function()
    local augend = require("dial.augend")
    require("dial.config").augends:register_group({
      default = {
        augend.integer.alias.decimal_int,
        augend.integer.alias.hex,
        augend.date.alias["%Y-%m-%d"],
        augend.date.alias["%Y/%m/%d"],
        augend.semver.alias.semver,
        augend.constant.alias.bool,
        augend.constant.new({ elements = { "True", "False" } }),
        augend.constant.new({ elements = { "&&", "||" }, word = false, cyclic = true }),
        augend.constant.new({ elements = { "and", "or" } }),
        augend.constant.new({ elements = { "let", "const" } }),
      },
    })
  end,
}
