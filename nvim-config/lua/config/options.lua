vim.o.winborder = "single"

vim.opt.backup = true
local backup_dir = vim.fn.expand(vim.fn.stdpath("cache") .. "/.vim_backup")
if vim.fn.isdirectory(backup_dir) == 0 then
  vim.fn.mkdir(backup_dir, "p")
end
vim.opt.backupdir = backup_dir
vim.opt.swapfile = false
vim.opt.mouse = ""

-- disable nvim intro
vim.opt.shortmess:append("sI")

vim.opt.laststatus = 3
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.cursorline = true
vim.opt.virtualedit = "block"
vim.opt.updatetime = 200
vim.opt.timeoutlen = 500
vim.opt.scrolloff = 4
vim.opt.sidescrolloff = 8
vim.opt.completeopt = "menu,menuone,noselect"
vim.opt.pumheight = 10
vim.opt.grepprg = "rg --vimgrep --smart-case"

-- folds are off until `zi`; foldexpr only loads vim.treesitter when folds are computed
vim.opt.foldenable = false
vim.opt.foldmethod = "expr"
vim.opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"

vim.opt.smoothscroll = true
vim.opt.splitright = true
vim.opt.splitbelow = true

vim.opt.smartindent = true
vim.opt.tabstop = 2
vim.opt.softtabstop = 2
vim.opt.shiftwidth = 2
vim.opt.expandtab = true

vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.wildmode = "longest:full,full"

vim.opt.shada = "!,'50,<10,s5,h"
vim.opt.undofile = true
vim.opt.undolevels = 10000
vim.opt.jumpoptions = "view"

-- コマンドライン補完
vim.opt.wildignorecase = true

-- 未保存のまま :q した時にエラーで止めず確認ダイアログを出す
vim.opt.confirm = true

-- 末尾の空白・タブなどを可視化
vim.opt.list = true
vim.opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }

-- git の diff.algorithm と揃える
vim.opt.diffopt:append({ "linematch:60", "algorithm:histogram" })

-- Linuxでもnixでpbcopyコマンドを提供しているので問題ない
-- SSH接続時はローカルのpbcopyが使えないのでOSC52でホスト側クリップボードに転送する
vim.g.clipboard = vim.env.SSH_CONNECTION
    and {
      name = "OSC 52",
      copy = {
        ["+"] = require("vim.ui.clipboard.osc52").copy("+"),
        ["*"] = require("vim.ui.clipboard.osc52").copy("*"),
      },
      paste = {
        ["+"] = require("vim.ui.clipboard.osc52").paste("+"),
        ["*"] = require("vim.ui.clipboard.osc52").paste("*"),
      },
    }
  or {
    name = "pbcopy",
    copy = { ["+"] = "pbcopy", ["*"] = "pbcopy" },
    paste = { ["+"] = "pbpaste", ["*"] = "pbpaste" },
    cache_enabled = 0,
  }
vim.opt.clipboard = "unnamedplus"

-- disable some default providers
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0

-- hide cmd
vim.opt.showcmd = false
vim.opt.cmdheight = 0
require("vim._core.ui2").enable()
