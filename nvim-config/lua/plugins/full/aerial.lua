local default_kinds = {
  "Class",
  "Constructor",
  "Enum",
  "Function",
  "Interface",
  "Module",
  "Method",
  "Struct",
}

return {
  "stevearc/aerial.nvim",
  cmd = { "AerialOpen", "AerialNavOpen" },
  dependencies = { "nvim-mini/mini.icons" },
  keys = {
    {
      "gsa",
      function()
        require("aerial").open()
      end,
      desc = "Open Outline (Aerial)",
    },
    {
      "gsd",
      function()
        require("aerial").close()
      end,
      desc = "Close Outline",
    },
    {
      "]f",
      function()
        require("aerial").next(vim.v.count1)
      end,
      desc = "Next Symbol",
    },
    {
      "[f",
      function()
        require("aerial").prev(vim.v.count1)
      end,
      desc = "Prev Symbol",
    },
  },
  ---@module 'aerial'
  ---@type aerial.SetupOpts
  opts = {
    layout = {
      default_direction = "left",
      placement = "edge",
      -- 既定の min_width は 10 で、内容が短いと細くなりすぎる
      min_width = 30,
      max_width = 40,
    },
    -- focus のある window の buffer を表示する。split を移ると outline も切り替わる
    attach_mode = "global",
    backends = {
      -- 既定と同じ順序。filetype ごとの上書きを足すため明示している
      _ = { "treesitter", "lsp", "markdown", "asciidoc", "man" },
      -- aerial の rust の query は impl の型が Foo / Foo<T> の形のときしか拾わず、
      -- std::option::Option<T> や &Foo への impl の中身が top level に出る
      rust = { "lsp", "treesitter" },
    },
    filter_kind = {
      -- 既定と同じ一覧。filetype ごとの上書きを足すため明示している
      _ = default_kinds,
      -- nixd の symbol はほぼ Variable / Field で、既定の絞り込みでは何も残らない
      nix = false,
      -- rust-analyzer は impl を Object として返す
      rust = vim.list_extend({ "Object" }, default_kinds),
    },
    keymaps = {
      -- 飛んだあとに outline を閉じる。select で source window に移ってから close する
      ["<S-CR>"] = {
        callback = function()
          local aerial = require("aerial")
          aerial.select()
          aerial.close()
        end,
        desc = "Jump to the symbol and close aerial",
      },
    },
    -- aerial の window でカーソルを動かすと、本文の該当箇所をハイライトする
    highlight_on_hover = true,
    show_guides = true,
  },
}
