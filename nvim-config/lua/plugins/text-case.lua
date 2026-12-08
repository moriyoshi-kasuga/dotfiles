return {
  "johmsalas/text-case.nvim",
  -- :Subs の対話的な置換は、起動時に読み込んでいないと最初の1回では効かない
  event = "VeryLazy",
  opts = {
    prefix = "gh",
  },
}
