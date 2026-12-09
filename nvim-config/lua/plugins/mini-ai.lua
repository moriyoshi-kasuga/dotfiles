return {
  "nvim-mini/mini.ai",
  event = "VeryLazy",
  -- f / c の query (textobjects.scm) を読むためだけに入れる。移動などの機能は使わない
  dependencies = { { "nvim-treesitter/nvim-treesitter-textobjects", branch = "main" } },
  opts = function()
    local ai = require("mini.ai")
    return {
      n_lines = 500,
      custom_textobjects = {
        f = ai.gen_spec.treesitter({ a = "@function.outer", i = "@function.inner" }),
        c = ai.gen_spec.treesitter({ a = "@class.outer", i = "@class.inner" }),
        o = ai.gen_spec.treesitter({
          a = { "@block.outer", "@conditional.outer", "@loop.outer" },
          i = { "@block.inner", "@conditional.inner", "@loop.inner" },
        }),
        -- 既定の f (関数呼び出し) は F に移す
        F = ai.gen_spec.function_call(),
      },
      mappings = {
        -- 次・前の対象を選ぶ割り当ては使わないので外す
        -- 既定の an / in は、0.12 の組み込みの incremental selection (v_an / v_in) とも衝突する
        around_next = "",
        inside_next = "",
        around_last = "",
        inside_last = "",
      },
    }
  end,
}
