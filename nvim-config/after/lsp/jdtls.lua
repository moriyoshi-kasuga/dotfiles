-- nvim-lspconfig and nvim-jdtls both ship lsp/jdtls.lua, and which one wins
-- depends on the runtimepath order. Everything they disagree on (cmd, root)
-- is set here, so it does not matter.

-- One workspace per project; the hash keeps same-named projects apart.
---@param root_dir string
local function workspace_dir(root_dir)
  local name = vim.fs.basename(root_dir)
  local hash = vim.fn.sha256(root_dir):sub(1, 8)
  return vim.fn.stdpath("cache") .. "/jdtls/" .. name .. "-" .. hash
end

---@type vim.lsp.Config
return {
  cmd = function(dispatchers, config)
    local cmd = { "jdtls" }
    if config.root_dir then
      vim.list_extend(cmd, { "-data", workspace_dir(config.root_dir) })
    end
    return vim.lsp.rpc.start(cmd, dispatchers, {
      cwd = config.cmd_cwd,
      env = config.cmd_env,
      detached = config.detached,
    })
  end,
  root_dir = function(bufnr, on_dir)
    local util = require("config.util")
    -- java files of a Scala project belong to metals (plugins/full/scala.lua)
    if util.scala_project_root(bufnr) then
      return
    end
    local root = util.jvm_build_root(bufnr)
    if root then
      on_dir(root)
    end
  end,
  on_attach = function(_, bufnr)
    ---@param mode string|string[]
    ---@param lhs string
    ---@param rhs function
    ---@param desc string
    local function map(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { silent = true, desc = desc, buffer = bufnr })
    end

    map("n", "<leader>co", function()
      require("jdtls").organize_imports()
    end, "Organize Imports")
    map({ "n", "x" }, "<leader>cv", function()
      require("jdtls").extract_variable({ visual = vim.fn.mode() ~= "n" })
    end, "Extract Variable")
    map({ "n", "x" }, "<leader>cc", function()
      require("jdtls").extract_constant({ visual = vim.fn.mode() ~= "n" })
    end, "Extract Constant")
    map("x", "<leader>cm", function()
      require("jdtls").extract_method({ visual = true })
    end, "Extract Method")
  end,
  settings = {
    java = {
      -- google-java-format formats through conform.nvim
      format = { enabled = false },
      eclipse = { downloadSources = true },
      maven = { downloadSources = true },
      configuration = { updateBuildConfiguration = "interactive" },
      inlayHints = {
        parameterNames = { enabled = "all" },
      },
      implementationsCodeLens = { enabled = false },
      referencesCodeLens = { enabled = false },
      signatureHelp = { enabled = true },
      contentProvider = { preferred = "fernflower" },
      completion = {
        favoriteStaticMembers = {
          "java.util.Objects.requireNonNull",
          "java.util.Objects.requireNonNullElse",
        },
      },
    },
  },
}
