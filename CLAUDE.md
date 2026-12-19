# dotfiles

層の分け方は README.md の「Module Hierarchy」に従う。

## host の足し方

- `hosts/<name>/default.nix` を作り、設定の名前と `people.flakeHost` を `<name>` にそろえる。nh はこの名前で設定を選ぶ。
- README の Hosts の表にも足す。`nix flake check` が設定の名前と照合する。
- hardware configuration は `_` で始まるファイル名にして、import-tree に読ませない。

## module の書き方

- `core` に書き足すのは `modules/core/` の下だけ。
- home の設定: `core`・`base`・`dev` のものは `flake.modules.homeManager.<層>` に書く。OS で絞るものと `pc` のものは `flake.modules.<nixos|darwin>.<名前>.people.home.imports` から入れる。`homeManager.*` の中で OS を判定しない。例外は両 OS のホストが選ぶ `lang.*` だけ。
- 任意の機能の名前は、定義するファイル名（ディレクトリならその名前）にする。`modules/lang/` の下は `lang.` を付ける。
- パッケージは、書いている class の一覧に入れる（`environment.systemPackages`・`home.packages`・`homebrew.casks`）。専用の option があるものはそちらに入れる（`programs.neovim.extraPackages`・`fonts.packages`・`library.libs`）。`users.users.<user>.packages` は使わない。
- 他の module やホストから値を受け取る option は、その値を使う module で宣言する。
- 設定ファイルを生成する module は、生成した内容を検査する check を同じファイルに置く。
- `lang.*` で nvim が使うもの（language server、formatter、linter）は `programs.neovim.extraPackages` に、それ以外は `home.packages` に入れる。nvim が使うものを足したら `nvim-config/lua/plugins/full/` の `lsp.lua`・`format.lua`・`lint.lua`（rust は `rust.lua`）にも足す。

## 方針

- `flake.modules.<class>.<aspect>` を直接書く dendritic pattern と import-tree を土台にする。重複を減らす let や小さな helper は、使う module の中や近くに置くなら自由に使ってよい。複数の host や module にまたがる wrapper や mkHost のような仕組みは、入れる前にユーザーに相談する。
- 構成の改善は、まず module の置き場所、aspect の切り方、host の import、設定の中身で解決する。
- README には最新の構成だけを書く。移行の手順や以前の構成はチャットで伝える。
- commitは基本しない。commitを指示されたらcommitを行う。
- switchはユーザーが行う。

## 検証

- 変更したら `nix flake check` を通す。全 host の評価、lint、生成した設定の検査、README の Hosts の照合が走る。普段の変更はこれで完了にしてよい。
- `nvim-config/` の中だけの変更は、`nix flake check` の代わりに `stylua --check nvim-config` を通せばよい。`nvim-config/` は out-of-store symlink で置かれ、Nix の評価に影響しないためだ。flake check のうち関係するのは stylua の lint だけになる。
- flake は git が追跡しているファイルしか見ないので、新しいファイルは評価の前に `git add` する。
- ファイルの移動や aspect の分割など、動作を変えないはずの大きな refactor では、影響する host の `config.system.build.toplevel.drvPath` を main と比べる。
  - main は `mkdir <dir> && git archive main | tar -x -C <dir>` で取り出し、`nix eval --raw <flake>#nixosConfigurations.<host>.config.system.build.toplevel.drvPath` (darwin は `darwinConfigurations`) を `path:<dir>` と `.` で比べる。
  - module の評価順が変わると list の順序だけ変わって drvPath がずれることがある (home-manager-path、nvim の wrapper など)。そのときは `home.packages` などを集合にして比べ、中身が同じなら問題なしとする。
