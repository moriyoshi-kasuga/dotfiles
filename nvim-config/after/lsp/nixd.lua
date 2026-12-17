-- NIXD_FLAKE と NIXD_FLAKE_HOST は modules/lang/nix.nix が wrapper の環境変数で渡す
-- 渡されていなければ、option 補完なしで nixpkgs だけを読む
local flake_path = vim.env.NIXD_FLAKE
local host = vim.env.NIXD_FLAKE_HOST
-- 既定の info では、1 request ごとの trace が stderr に出て lsp.log に ERROR として残る
local cmd = { "nixd", "--log=error" }

if not flake_path or flake_path == "" or not host or host == "" then
  return {
    cmd = cmd,
    settings = {
      nixd = {
        nixpkgs = { expr = "import <nixpkgs> { }" },
        formatting = { command = { "nixfmt" } },
      },
    },
  }
end

local flake = ("(builtins.getFlake %q)"):format(flake_path)
local host_config = ("%s.%s"):format(flake, host)

-- nixos と darwin の option は、今の host の OS に限らずどちらも補完したい
-- どの host でも option の定義は同じなので、それぞれ最初の host から読む
---@param attr string
local function first_config(attr)
  return ("(builtins.head (builtins.attrValues %s.%s))"):format(flake, attr)
end

return {
  cmd = cmd,
  settings = {
    nixd = {
      -- overlay や allowUnfree を含め、この host が実際に使う pkgs
      nixpkgs = { expr = host_config .. ".pkgs" },
      options = {
        nixos = { expr = first_config("nixosConfigurations") .. ".options" },
        darwin = { expr = first_config("darwinConfigurations") .. ".options" },
        ["home-manager"] = { expr = host_config .. ".options.home-manager.users.type.getSubOptions [ ]" },
      },
      formatting = { command = { "nixfmt" } },
    },
  },
}
