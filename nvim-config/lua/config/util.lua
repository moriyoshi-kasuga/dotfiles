local M = {}

---@return boolean
M.is_in_simple_mode = function()
  return vim.env.NVIM_SIMPLE_MODE == "1"
end

-- Root of the gradle, maven or ant build a buffer or path belongs to. The
-- outermost build root comes first, so a submodule of a multi-module project
-- resolves to its parent.
---@param source integer|string
---@return string?
M.jvm_build_root = function(source)
  return vim.fs.root(source, {
    { "mvnw", "gradlew", "settings.gradle", "settings.gradle.kts" },
    { "pom.xml", "build.gradle", "build.gradle.kts", "build.xml" },
    ".git",
  })
end

---@type table<string, boolean>
local has_scala_sources = {}

-- Root of the Scala project a buffer or path belongs to: an sbt or mill
-- build, or a gradle or maven build with Scala sources in it or in one of its
-- direct submodules. Metals serves every file under it, java included, and
-- jdtls stays out of it.
---@param source integer|string
---@return string?
M.scala_project_root = function(source)
  local root = vim.fs.root(source, { "build.sbt", "build.mill", "build.sc" })
  if root then
    return root
  end
  root = M.jvm_build_root(source)
  if not root then
    return nil
  end
  if has_scala_sources[root] == nil then
    has_scala_sources[root] = vim.fn.glob(root .. "/src/*/scala") ~= "" or vim.fn.glob(root .. "/*/src/*/scala") ~= ""
  end
  return has_scala_sources[root] and root or nil
end

-- Run an LSP request that returns Locations (e.g. a file-references request)
-- and show the result in fzf-lua's quickfix picker, the same way `gr` does
-- for the built-in references handler.
---@param bufnr integer
---@param method string
---@param params any
M.lsp_locations_to_fzf = function(bufnr, method, params)
  vim.lsp.buf_request(bufnr, method, params, function(err, result, ctx)
    if err or not result or vim.tbl_isempty(result) then
      return
    end
    local client = vim.lsp.get_client_by_id(ctx.client_id)
    local items = vim.lsp.util.locations_to_items(result, client and client.offset_encoding or "utf-16")
    vim.fn.setqflist(items)
    require("fzf-lua").quickfix()
  end)
end

-- Copy a path to the clipboard registers.
---@param path string
M.copy_path = function(path)
  vim.fn.setreg("*", path)
  vim.notify("Copied: " .. path, vim.log.levels.INFO)
end

-- Pick one of the candidates with vim.ui.select and copy its path.
---@param candidates {label: string, value: string}[]
M.select_path_to_copy = function(candidates)
  vim.ui.select(candidates, {
    prompt = "Copy Path:",
    format_item = function(item)
      return string.format("%-20s %s", item.label, item.value)
    end,
  }, function(item)
    if item then
      M.copy_path(item.value)
    end
  end)
end

return M
