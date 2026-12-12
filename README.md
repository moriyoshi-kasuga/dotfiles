# Dotfiles

macOS / NixOS 向けの Nix Flakes + Home Manager 構成です。

## Prerequisites

- [Nix](https://nixos.org/download.html)
- git

## Setup

`$HOME/dotfiles` にcloneすることを前提としています。

```sh
git clone --depth 1 https://github.com/moriyoshi-kasuga/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

### git の個人設定

`user.name` / `user.email` などマシンごとの git 設定はリポジトリに含めず、`~/.config/git/local` に書きます。
git の設定がこのファイルを include しており、ファイルが無ければ読み飛ばされます。

```gitconfig
[user]
	name = Your Name
	email = you@example.com
```

## Apply

初回は `init.sh` で適用します。nh を flake.lock の nixpkgs から借りて動かします。

```sh
./init.sh <name>    # <name> は Hosts の Name
```

一度適用すると [nh](https://github.com/nix-community/nh) が入り、`NH_FLAKE` にこのリポジトリとホストが設定されます。
以降はどのディレクトリからでも nh を使います。古い世代の掃除も nh が週 1 回行います。

```sh
nh os switch        # NixOS (--ask で差分を確認してから適用)
nh os boot          # NixOS, 次回起動時に適用
nh darwin switch    # macOS
nh os switch -u     # flake update してから適用
```

## Hosts

| Name           | OS              | 用途                     |
| :------------- | :-------------- | :----------------------- |
| `desktop`      | NixOS (x86_64)  | メインデスクトップ (GUI) |
| `laptop-nixos` | NixOS (x86_64)  | ノートPC (NixOS, GUI)    |
| `sv-main`      | NixOS (x86_64)  | サーバー (GUI なし)      |
| `laptop-mac`   | macOS (aarch64) | ノートPC (macOS)         |
| `job`          | macOS (aarch64) | 仕事用                   |

## Environment

unixpornではなく、シンプルさを保つための設定です。

| Component      | Software                                                         |
| :------------- | :--------------------------------------------------------------- |
| **Compositor** | [Niri](https://github.com/niri-wm/niri) (Scrolling Compositor)   |
| **Shell UI**   | [Noctalia-shell](https://github.com/noctalia-dev/noctalia-shell) |
| **Terminal**   | [WezTerm](https://wezterm.org)                                   |
| **Editor**     | [Neovim](https://neovim.io)                                      |
| **Shell**      | [Fish](https://fishshell.com)                                    |
| **Theme**      | [Catppuccin Macchiato](https://github.com/catppuccin/catppuccin) |
| **Font**       | Maple Mono Normal NL NF (既定、`style.fonts.monospace` で変更)   |

## Module Hierarchy

[dendritic pattern](https://github.com/mightyiam/dendritic) を採用しています。
`modules/` と `hosts/` 以下の `.nix` ファイルはすべて [flake-parts](https://flake.parts) モジュールで、[import-tree](https://github.com/vic/import-tree) が再帰的に import します。
ディレクトリは OS ではなく機能ごとに分けています。

ホストは次の 4 つの層と、必要な機能を個別に import します。

| 名前   | 対象                 | 内容                                                          |
| :----- | :------------------- | :------------------------------------------------------------ |
| `core` | 全ホスト             | nix、nh、ユーザー、home-manager                               |
| `base` | 全ホスト             | OS の基本設定、zsh、vim、git、テーマ、tailscale               |
| `dev`  | 端末で作業するホスト | fish と shell の道具、neovim、tmux、CLI ツール                |
| `pc`   | 画面を持つホスト     | terminal、font、壁紙、デスクトップ環境 (NixOS) / macOS の設定 |

## License

[MIT](./LICENSE)
