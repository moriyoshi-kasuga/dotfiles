local function augroup(name)
  return vim.api.nvim_create_augroup("mori_" .. name, { clear = true })
end

vim.api.nvim_create_autocmd("TextYankPost", {
  group = augroup("highlight_yank"),
  callback = function()
    vim.hl.on_yank()
  end,
})

-- auto reload file when changed outside nvim
vim.api.nvim_create_autocmd({ "FocusGained", "TermClose", "TermLeave" }, {
  group = augroup("checktime"),
  callback = function()
    if vim.o.buftype ~= "nofile" then
      vim.cmd("checktime")
    end
  end,
})

-- nvim 0.12 では、未編集の buffer を reload すると inlay hint が消えたまま戻らない
-- reload の前後で LSP の buffer version がどちらも0になり、hint の再描画が飛ばされるため
-- 以前は checktime の前後で toggle し、rust-analyzer での "Invalid 'col'" の crash も避けていた
-- 0.12.6 では crash が再現しなかったのでこの形にした。再発したら commit 5445fba の形に戻す
vim.api.nvim_create_autocmd("FileChangedShellPost", {
  group = augroup("inlay_hint_reload"),
  callback = function(event)
    if vim.lsp.inlay_hint.is_enabled({ bufnr = event.buf }) then
      vim.lsp.inlay_hint.enable(false, { bufnr = event.buf })
      vim.lsp.inlay_hint.enable(true, { bufnr = event.buf })
    end
  end,
})

-- grammars come from Nix (TREESITTER_GRAMMARS).
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("treesitter_start"),
  callback = function(event)
    pcall(vim.treesitter.start, event.buf)
  end,
})

-- resize splits when terminal is resized
vim.api.nvim_create_autocmd("VimResized", {
  group = augroup("resize_splits"),
  callback = function()
    local current_tab = vim.fn.tabpagenr()
    vim.cmd("tabdo wincmd =")
    vim.cmd("tabnext " .. current_tab)
  end,
})

-- close utility windows with q
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("close_with_q"),
  pattern = {
    "help",
    "qf",
    "checkhealth",
    "man",
    "neotest-output",
    "neotest-output-panel",
    "neotest-summary",
    "grug-far",
    "aerial",
    "kilnoutput",
  },
  callback = function(event)
    vim.bo[event.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = event.buf, silent = true })
  end,
})

-- go to last loc when opening a buffer
vim.api.nvim_create_autocmd("BufReadPost", {
  group = augroup("last_loc"),
  callback = function(event)
    local buf = event.buf
    if vim.bo[buf].filetype == "gitcommit" or vim.b[buf].last_loc then
      return
    end
    vim.b[buf].last_loc = true
    local mark = vim.api.nvim_buf_get_mark(buf, '"')
    local lcount = vim.api.nvim_buf_line_count(buf)
    if mark[1] > 0 and mark[1] <= lcount then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})
