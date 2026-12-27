return {
  {
    "scalameta/nvim-metals",
    -- java too: metals serves the java files of a Scala project
    ft = { "scala", "sbt", "java" },
    dependencies = {
      "saghen/blink.cmp",
    },
    config = function(self)
      local metals = require("metals")
      local util = require("config.util")
      local config = metals.bare_config()

      -- The same root jdtls steps aside for. Scala files outside a project
      -- (scala-cli scripts) fall back to nvim-metals' own search.
      local default_find_root_dir = require("metals.rootdir").find_root_dir
      config.find_root_dir = function(patterns, startpath, max_project_nesting)
        return util.scala_project_root(startpath) or default_find_root_dir(patterns, startpath, max_project_nesting)
      end

      -- nvim-metals starts metals with vim.lsp.start, which does not merge vim.lsp.config("*")
      config.capabilities = require("blink.cmp").get_lsp_capabilities()

      config.init_options = {
        -- the status line does not show them, and show-message is noisy
        statusBarProvider = "off",
        bspStatusBarProvider = "off",
      }

      -- metals from lang.scala, built on the JDK of lang.java (v1 for now; see
      -- modules/lang/scala.nix for why not v2 yet). nvim-metals appends JVM
      -- options as -J args, which the Nix wrapper hands to metals itself, not
      -- to the JVM. Setting cmd makes nvim-metals append nothing.
      config.cmd = { "metals" }

      -- Nested under `metals` to skip nvim-metals' check of setting names: it only
      -- knows automaticImportBuild, but metals 1.6.9 reads autoImportBuilds.
      -- Misspelled names are not reported either.
      config.settings = {
        metals = {
          useGlobalExecutable = true,
          -- runs bloopInstall without gradle's configuration cache, which
          -- gradle-bloop does not support (modules/lang/scala.nix)
          gradleScript = vim.fn.exepath("metals-gradle"),
          inlayHints = {
            inferredTypes = { enable = true },
            hintsInPatternMatch = { enable = true },
          },
          -- re-import without asking when the build definition changes
          autoImportBuilds = "all",
          -- prefer the BSP server of the build tool (mill, sbt) over Bloop
          defaultBspToBuildTool = true,
        },
      }

      config.handlers = {
        -- drop diagnostics for the files metals generates under .metals/
        ["textDocument/publishDiagnostics"] = function(err, result, ctx)
          if result and result.uri and result.uri:find("/.metals/", 1, true) then
            return
          end
          vim.lsp.diagnostic.on_publish_diagnostics(err, result, ctx)
        end,
      }

      config.on_attach = function(_, bufnr)
        ---@param lhs string
        ---@param rhs function
        ---@param desc string
        local function map(lhs, rhs, desc)
          vim.keymap.set("n", lhs, rhs, { silent = true, desc = desc, buffer = bufnr })
        end

        map("<leader>co", metals.organize_imports, "Organize Imports")
        map("<leader>ci", metals.import_build, "Import Build")
        map("<leader>cM", metals.commands, "Metals Commands")
        map("<leader>cw", metals.hover_worksheet, "Hover Worksheet")
      end

      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("mori_metals", { clear = true }),
        pattern = self.ft,
        callback = function(args)
          -- outside a Scala project, java files are left to jdtls
          if vim.bo[args.buf].filetype == "java" and not util.scala_project_root(args.buf) then
            return
          end
          metals.initialize_or_attach(config)
        end,
      })
    end,
  },
}
