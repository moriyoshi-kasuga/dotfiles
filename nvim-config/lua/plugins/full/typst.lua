return {
  "chomosuke/typst-preview.nvim",
  ft = "typst",
  version = "1.*",
  opts = {
    -- Use the tinymist on PATH (lang.typst) instead of downloading another one.
    dependencies_bin = { tinymist = "tinymist" },
  },
}
