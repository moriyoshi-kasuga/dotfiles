_:

let
  mkConfig =
    pkgs:
    (pkgs.formats.toml { }).generate "tombi-config.toml" {
      # Cargo.toml などは、schema に従ってキーと配列の値が並べ替わる
      schema.format.rules = {
        array-values-order.enabled = false;
        table-keys-order.enabled = false;
      };
      # 元の書き方をなるべく残す
      format.rules = {
        comment-style = "preserve";
        date-time-delimiter = "preserve";
        # 上限なしの指定はないので、最大値にする
        group-blank-lines-limit = 255;
        string-quote-style = "preserve";
        trailing-comment-space-width = 1;
      };
    };
in
{
  perSystem =
    { pkgs, ... }:
    {
      # 整形しても変わらないはずの Cargo.toml で、生成した設定が効いているかを見る
      checks.tombi-config = pkgs.runCommand "tombi-config" { nativeBuildInputs = [ pkgs.tombi ]; } ''
        export HOME=$TMPDIR XDG_CONFIG_HOME=$TMPDIR/config
        install -D ${mkConfig pkgs} "$XDG_CONFIG_HOME/tombi/config.toml"
        mkdir work && cd work
        cat > Cargo.toml <<'EOF'
        [dependencies]
        serde = { version = "1", features = ["rc", "derive"] }
        #comment
        anyhow = '1' # trailing


        bytes = "1"

        [package]
        version = "0.1.0"
        name = "x"

        [package.metadata.x]
        date = 2001-01-01 00:00:00
        EOF
        tombi format --offline --diff --check Cargo.toml
        touch "$out"
      '';
    };

  flake.modules.homeManager."lang.toml" =
    { pkgs, ... }:
    {
      programs.neovim.extraPackages = [ pkgs.tombi ];
      # プロジェクトに tombi.toml などがあれば、そちらだけが使われる
      xdg.configFile."tombi/config.toml".source = mkConfig pkgs;
    };
}
