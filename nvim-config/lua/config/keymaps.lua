local map = vim.keymap.set

map("n", "<leader>q", "<cmd>restart<cr>", { desc = "Restart Neovim" })
map("n", "<leader>n", "<cmd>enew | set ft=markdown<cr>", { desc = "New Blank Buf with md" })
map("n", "<leader>N", "<cmd>help news<cr>", { desc = "Neovim News" })

-- Neovim 既定の LSP の割り当て（grn・gra・grr・gri・grt・grx）は意図して使わない
-- 3打鍵のキーを好まないため、同じ機能は fzf.lua の gr・ga・gI・gy などの2打鍵に置いている
-- 既定の割り当てが残っていると、gr が timeoutlen のあいだ待たされるので消す
for _, lhs in ipairs({ "grn", "gra", "grr", "gri", "grt", "grx" }) do
  pcall(vim.keymap.del, "n", lhs)
end
pcall(vim.keymap.del, "x", "gra")

map("n", "<C-S-j>", "<cmd>m .+1<cr>==", { desc = "Move Down" })
map("n", "<C-S-k>", "<cmd>m .-2<cr>==", { desc = "Move Up" })
map("i", "<C-S-j>", "<esc><cmd>m .+1<cr>==gi", { desc = "Move Down" })
map("i", "<C-S-k>", "<esc><cmd>m .-2<cr>==gi", { desc = "Move Up" })
map("x", "<C-S-j>", ":m '>+1<cr>gv=gv", { desc = "Move Down" })
map("x", "<C-S-k>", ":m '<-2<cr>gv=gv", { desc = "Move Up" })

-- Deleting without yanking empty line
map("n", "dd", function()
  return vim.api.nvim_get_current_line():match("^%s*$") ~= nil and '"_dd' or "dd"
end, { expr = true, desc = "Don't yank empty line to clipboard" })

-- Move to window using the <ctrl> hjkl keys
map("n", "<C-h>", "<C-w>h", { desc = "Go to Left Window" })
map("n", "<C-j>", "<C-w>j", { desc = "Go to Lower Window" })
map("n", "<C-k>", "<C-w>k", { desc = "Go to Upper Window" })
map("n", "<C-l>", "<C-w>l", { desc = "Go to Right Window" })

map("n", "<leader>wv", "<C-w>v", { desc = "Vertical split" })
map("n", "<leader>ws", "<C-w>s", { desc = "Horizontal split" })
map("n", "<leader>wo", "<C-w>o", { desc = "Close Other window" })

map("n", "<leader>h", "<cmd>noh<CR>", { desc = "Clear Highlights" })
map("n", "*", [[<cmd>let @/ = '\<' . expand('<cword>') . '\>' | set hls<cr>]], { desc = "Search Word (No Jump)" })

map("n", "<leader>i", function()
  vim.cmd.packadd("nvim.undotree")
  require("undotree").open({ command = "topleft 30vnew" })
end, { desc = "Undo Tree" })

-- better indenting
map("x", "<", "<gv", { desc = "Indent Left" })
map("x", ">", ">gv", { desc = "Indent Right" })

-- Add undo break-points
map("i", ",", ",<c-g>u")
map("i", ".", ".<c-g>u")
map("i", ";", ";<c-g>u")

map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { desc = "Down", expr = true, silent = true })
map({ "n", "x" }, "<Down>", "v:count == 0 ? 'gj' : 'j'", { desc = "Down", expr = true, silent = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { desc = "Up", expr = true, silent = true })
map({ "n", "x" }, "<Up>", "v:count == 0 ? 'gk' : 'k'", { desc = "Up", expr = true, silent = true })

map("n", "<C-g>d", "<cmd>tabclose<cr>", { desc = "Close Tab" })
map("n", "<C-g>o", "<cmd>tabonly<cr>", { desc = "Close Other Tab" })
map("n", "<C-g>n", "<cmd>tabnext<cr>", { desc = "Tab Next" })
map("n", "<C-g>p", "<cmd>tabprevious<cr>", { desc = "Tab Prev" })
map("n", "<C-g>c", "<cmd>tabnew<cr>", { desc = "Tab New" })
map("n", "<C-g>t", function()
  vim.cmd.tabnew()
  vim.cmd.term()
  vim.cmd.startinsert()
end, { desc = "Tab New with Term" })
map("n", "<C-g><", "<cmd>-tabmove<cr>", { desc = "Move Tab Left" })
map("n", "<C-g>>", "<cmd>+tabmove<cr>", { desc = "Move Tab Right" })
for i = 1, 9 do
  map("n", "<C-g>" .. i, "<cmd>tabnext " .. i .. "<cr>", { desc = "Go to Tab " .. i })
end

map("n", "<C-w><C-h>", [[<cmd>vertical resize +5<cr>]], { desc = "Increase window width" })
map("n", "<C-w><C-l>", [[<cmd>vertical resize -5<cr>]], { desc = "Decrease window width" })
map("n", "<C-w><C-k>", [[<cmd>horizontal resize +2<cr>]], { desc = "Increase window height" })
map("n", "<C-w><C-j>", [[<cmd>horizontal resize -2<cr>]], { desc = "Decrease window height" })

-- cwd の下で前回最後に開いていたファイルを開き直す。v:oldfiles は shada が新しい順に保存している
map("n", "<leader>o", function()
  local cwd = vim.fs.normalize(vim.fn.getcwd()) .. "/"
  local cur = vim.api.nvim_buf_get_name(0)
  for _, f in ipairs(vim.v.oldfiles) do
    f = vim.fs.normalize(f)
    if f ~= cur and vim.startswith(f, cwd) and vim.uv.fs_stat(f) then
      vim.cmd.edit(vim.fn.fnameescape(f))
      return
    end
  end
  vim.notify("No recent file in cwd", vim.log.levels.WARN)
end, { desc = "Open Last File in cwd" })

local function uuidv7()
  local t = vim.uv.clock_gettime("realtime")
  ---@diagnostic disable-next-line: need-check-nil
  local ms = t.sec * 1000 + math.floor(t.nsec / 1e6)
  local b = { vim.uv.random(10):byte(1, -1) }
  b[1] = bit.bor(bit.band(b[1], 0x0f), 0x70) -- version 7
  b[3] = bit.bor(bit.band(b[3], 0x3f), 0x80) -- variant 10xx
  local hex = ("%012x"):format(ms) .. ("%02x"):rep(10):format(unpack(b))
  return ("%s-%s-%s-%s-%s"):format(hex:sub(1, 8), hex:sub(9, 12), hex:sub(13, 16), hex:sub(17, 20), hex:sub(21))
end
map("i", "<C-g>i", uuidv7, { expr = true, desc = "Insert UUIDv7" })
