_:

{
  flake.modules.homeManager."lang.java" =
    { pkgs, ... }:
    let
      jdk = pkgs.jdk25;

      # Lombok は javaagent として JVM の起動時に渡す必要があるので、jdtls 自体に組み込む。
      # nvim 側の設定に頼らずに Lombok が効く。
      jdtls = pkgs.symlinkJoin {
        name = "jdtls-with-lombok";
        paths = [ pkgs.jdt-language-server ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/jdtls \
            --add-flags "--jvm-arg=-javaagent:${pkgs.lombok}/share/java/lombok.jar"
        '';
      };
    in
    {
      # JAVA_HOME も設定する。gradle と maven の wrapper は JAVA_HOME が無いときだけ自前の JDK を使う
      programs.java = {
        enable = true;
        package = jdk;
      };
      home.packages = [
        # nixpkgs の gradle は gradle_8 で、Java 25 の上では動かない
        pkgs.gradle_9
        # 既定の JDK 21 が入らないように、同じ JDK を使わせる
        (pkgs.maven.override { jdk_headless = jdk; })
      ];
      programs.neovim.extraPackages = [
        jdtls
        pkgs.google-java-format
      ];
    };
}
