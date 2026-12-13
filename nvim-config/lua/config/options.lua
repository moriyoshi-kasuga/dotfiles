vim.o.winborder = "single"

-- cmdheight は fold の設定より先に変える。後から変えるとウィンドウの高さが変わって fold が計算され、
-- 起動時に foldexpr 経由で vim.treesitter が読まれてしまう
vim.opt.showcmd = false
vim.opt.cmdheight = 0

vim.opt.backup = true
-- 既定の "."（編集中のファイルの隣）を外し、stdpath("state")/backup// だけにする
-- ディレクトリは nvim が作り、末尾の // で同名ファイルの backup も衝突しない
vim.opt.backupdir:remove(".")
vim.opt.swapfile = false
vim.opt.mouse = ""

-- disable nvim intro
vim.opt.shortmess:append("sI")

vim.opt.laststatus = 3
-- cwd からの相対パスと、記録中のマクロだけを出す
vim.opt.statusline = "%{expand('%:~:.')}%m%r%=%{reg_recording() !=# '' ? 'Recording @' . reg_recording() : ''}"
-- 記録の開始と終了で statusline を描き直す
-- RecordingLeave の時点では reg_recording() がまだ値を返すので、1 拍遅らせる
vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave" }, {
  callback = function()
    vim.schedule(function()
      vim.cmd.redrawstatus()
    end)
  end,
})

vim.opt.number = true
vim.opt.relativenumber = true
-- 現在行も相対番号と同じく右寄せにする。現在行は必ず CursorLineNr で highlight する
vim.opt.signcolumn = "no"
vim.o.statuscolumn = "%=%{%v:relnum ? '' : '%#CursorLineNr#'%}%{v:virtnum ? '' : (v:relnum ? v:relnum : v:lnum)} "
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
vim.opt.jumpoptions = "stack,view,clean"

vim.opt.smartindent = true
vim.opt.tabstop = 2
vim.opt.softtabstop = 2
vim.opt.shiftwidth = 2
vim.opt.expandtab = true

vim.opt.ignorecase = true
vim.opt.smartcase = true
-- :s の置換結果を、画面外の行も含めて分割ウィンドウでプレビューする
vim.opt.inccommand = "split"
vim.opt.wildmode = "longest:full,full"

vim.opt.shada = "!,'50,<10,s5,h"
vim.opt.undofile = true
vim.opt.undolevels = 10000

-- コマンドライン補完
vim.opt.wildignorecase = true

-- プロジェクトの .nvim.lua を読む。親ディレクトリも探し、初回と変更時は :trust で確認する
vim.opt.exrc = true

-- 未保存のまま :q した時にエラーで止めず確認ダイアログを出す
vim.opt.confirm = true

-- 末尾の空白・タブなどを可視化
vim.opt.list = true
vim.opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }

-- git の diff.algorithm と揃える
vim.opt.diffopt:append({ "linematch:60", "algorithm:histogram" })

-- Linuxでもnixでpbcopyコマンドを提供しているので、自動検出に任せずpbcopyを指定する
-- SSH接続時はローカルのpbcopyが使えないのでOSC52でホスト側クリップボードに転送する
vim.g.clipboard = vim.env.SSH_CONNECTION and "osc52" or "pbcopy"
vim.opt.clipboard = "unnamedplus"

-- disable some default providers
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
