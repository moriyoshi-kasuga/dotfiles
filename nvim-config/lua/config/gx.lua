-- gx を拡張し、カーソル下の参照を開く
-- 上から順に試し、どれにも当たらなければ Neovim 既定の gx に任せる
-- GitHub に行き先があるものは gh browse で開く

-- 既定の gx は user config より前に定義されるので、上書きする前に取っておく
local default_gx = vim.fn.maparg("gx", "n", false, true).callback

local function notify_error(msg)
  vim.notify(msg, vim.log.levels.ERROR, { title = "gx" })
end

local function open_url(url)
  local _, err = vim.ui.open(url)
  if err then
    notify_error(err)
  end
end

---@param args string[]
---@param cwd string
local function gh_browse(args, cwd)
  local cmd = vim.list_extend({ "gh", "browse" }, args)
  vim.system(cmd, { cwd = cwd, text = true }, function(r)
    if r.code ~= 0 then
      vim.schedule(function()
        notify_error(vim.trim(r.stderr))
      end)
    end
  end)
end

-- 行の中で pattern に当たり、かつカーソル位置を含む最初の箇所を返す
---@return integer? start
---@return string ...captures
local function find_at(line, col, pattern)
  local init = 1
  while true do
    local res = { line:find(pattern, init) }
    local s, e = res[1], res[2]
    if not s then
      return nil
    end
    if s <= col and col <= e then
      return s, unpack(res, 3)
    end
    init = e + 1
  end
end

local function strip_trailing_punct(s)
  return (s:gsub("[.,;:!?)%]}]+$", ""))
end

---@class GxCtx
---@field line string
---@field col integer 1-based
---@field root string? git リポジトリのルート

-- 当たったら開いて true を返す
---@type (fun(ctx: GxCtx): boolean?)[]
local handlers = {
  -- markdown link: [text](url)
  -- URL 以外の target は既定の gx に任せる
  function(ctx)
    local _, url = find_at(ctx.line, ctx.col, "%[[^%]]*%]%((%a[%w+.-]*://[^)%s]+)%)")
    if url then
      open_url(url)
      return true
    end
  end,

  -- scheme 付きの URL
  function(ctx)
    local _, url = find_at(ctx.line, ctx.col, "(%a[%w+.-]*://[^%s<>\"'`]+)")
    if url then
      open_url(strip_trailing_punct(url))
      return true
    end
  end,

  -- CVE ID
  function(ctx)
    local _, id = find_at(ctx.line, ctx.col, "(CVE%-%d%d%d%d%-%d%d%d%d+)")
    if id then
      open_url("https://nvd.nist.gov/vuln/detail/" .. id)
      return true
    end
  end,

  -- 別リポジトリの issue / PR 番号: owner/repo#123
  function(ctx)
    local _, repo, num = find_at(ctx.line, ctx.col, "%f[%w_.-]([%w_.-]+/[%w_.-]+)#(%d+)%f[^%w]")
    if repo then
      ---@diagnostic disable-next-line: param-type-mismatch
      gh_browse({ num, "--repo", repo }, vim.uv.cwd())
      return true
    end
  end,

  -- issue / PR 番号: #123
  function(ctx)
    local s, num = find_at(ctx.line, ctx.col, "#(%d+)%f[^%w]")
    -- &#123; のような文字参照や foo#1 は除く
    if not s or (s > 1 and ctx.line:sub(s - 1, s - 1):match("[%w&]")) then
      return
    end
    ---@diagnostic disable-next-line: param-type-mismatch
    gh_browse({ num }, ctx.root or vim.uv.cwd())
    return true
  end,

  -- lazy.nvim の spec などに書く 'owner/repo'
  function(ctx)
    if vim.bo.filetype ~= "lua" then
      return
    end
    local _, repo = find_at(ctx.line, ctx.col, "[\"']([%w_.-]+/[%w_.-]+)[\"']")
    if repo then
      ---@diagnostic disable-next-line: param-type-mismatch
      gh_browse({ "--repo", repo }, vim.uv.cwd())
      return true
    end
  end,

  -- git commit hash
  -- ただの英単語や UUID も当たるので、リポジトリに commit として実在するものだけ開く
  function(ctx)
    if not ctx.root then
      return
    end
    local _, hash = find_at(ctx.line, ctx.col, "%f[%w](%x+)%f[^%w]")
    if not hash or #hash < 7 or #hash > 40 then
      return
    end
    local r = vim.system({ "git", "cat-file", "-e", hash .. "^{commit}" }, { cwd = ctx.root }):wait()
    if r.code == 0 then
      gh_browse({ hash }, ctx.root)
      return true
    end
  end,
}

vim.keymap.set("n", "gx", function()
  local ctx = {
    line = vim.api.nvim_get_current_line(),
    col = vim.api.nvim_win_get_cursor(0)[2] + 1,
    root = vim.fs.root(0, ".git"),
  }
  for _, handler in ipairs(handlers) do
    if handler(ctx) then
      return
    end
  end
  if default_gx then
    default_gx()
  end
end, { desc = "Open reference under cursor" })
