# dotfiles

module や host の置き場所と書き方は、README.md の「Hosts」と「Module Hierarchy」に従う。

## 方針

- `flake.modules.<class>.<aspect>` を直接書く dendritic pattern と import-tree を土台にする。重複を減らす let や小さな helper は、使う module の中や近くに置くなら自由に使ってよい。複数の host や module にまたがる wrapper や mkHost のような仕組みは、入れる前にユーザーに相談する。
- 構成の改善は、まず module の置き場所、aspect の切り方、host の import、設定の中身で解決する。
- README には最新の構成だけを書く。移行の手順や以前の構成はチャットで伝える。
- commit と switch はユーザーがする。

## 検証

- 変更したら `nix flake check` を通す。全 host の評価、lint、生成した設定の検査、README の一覧の照合が走る。普段の変更はこれで完了にしてよい。
- `nvim-config/` の中だけの変更は、`nix flake check` の代わりに `stylua --check nvim-config` を通せばよい。`nvim-config/` は out-of-store symlink で置かれ、Nix の評価に影響しないためだ。flake check のうち関係するのは stylua の lint だけになる。
- flake は git が追跡しているファイルしか見ないので、新しいファイルは評価の前に `git add` する。
- ファイルの移動や aspect の分割など、動作を変えないはずの大きな refactor では、影響する host の `config.system.build.toplevel.drvPath` を main と比べる。
  - main は `mkdir <dir> && git archive main | tar -x -C <dir>` で取り出し、`nix eval --raw <flake>#nixosConfigurations.<host>.config.system.build.toplevel.drvPath` (darwin は `darwinConfigurations`) を `path:<dir>` と `.` で比べる。
  - module の評価順が変わると list の順序だけ変わって drvPath がずれることがある (home-manager-path、nvim の wrapper など)。そのときは `home.packages` などを集合にして比べ、中身が同じなら問題なしとする。
