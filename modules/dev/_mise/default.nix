# nixpkgs の mise は更新が遅く、ソースからのビルドも重いので、公式のビルド済みバイナリを使う。
# version と hash は SHASUMS256.txt から読む。更新するときはこのファイルを取り直す。
#   curl -fsSL https://github.com/jdx/mise/releases/latest/download/SHASUMS256.txt -o modules/dev/_mise/SHASUMS256.txt
{
  lib,
  stdenvNoCC,
  fetchurl,
  installShellFiles,
}:

let
  inherit (stdenvNoCC.hostPlatform) system;

  # Linux は static link の musl 版にして、nix-ld や patchelf を要らなくする
  target =
    {
      x86_64-linux = "linux-x64-musl";
      aarch64-darwin = "macos-arm64";
    }
    .${system} or (throw "mise: ${system} のバイナリを指定していない");

  # [ hash ファイル名 version ]
  release =
    lib.findFirst (match: match != null) (throw "mise: SHASUMS256.txt に ${target} の tar.gz がない")
      (
        map (builtins.match "([0-9a-f]{64})  \\./(mise-v([0-9.]+)-${target}\\.tar\\.gz)") (
          lib.splitString "\n" (builtins.readFile ./SHASUMS256.txt)
        )
      );
  version = lib.elemAt release 2;
in
stdenvNoCC.mkDerivation {
  pname = "mise";
  inherit version;

  src = fetchurl {
    url = "https://github.com/jdx/mise/releases/download/v${version}/${lib.elemAt release 1}";
    sha256 = lib.elemAt release 0;
  };

  nativeBuildInputs = [ installShellFiles ];

  # macOS のコード署名を壊さない
  dontStrip = true;

  # 同梱の share/fish/vendor_conf.d は入れない。fish が自動で読み、home-manager の activate と重複する
  installPhase = ''
    runHook preInstall

    install -Dm755 bin/mise -t $out/bin
    installManPage man/man1/mise.1

    export HOME=$TMPDIR
    installShellCompletion --cmd mise \
      --fish <($out/bin/mise completion fish) \
      --zsh <($out/bin/mise completion zsh)

    # self-update を無効にする
    mkdir -p $out/lib/mise
    touch $out/lib/mise/.disable-self-update

    runHook postInstall
  '';

  meta.mainProgram = "mise";
}
