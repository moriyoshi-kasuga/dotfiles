_:

{
  flake.modules.homeManager."lang.scala" =
    { config, pkgs, ... }:
    let
      # Scala の道具の wrapper は JAVA_HOME を --set で上書きするので、自分の JAVA_HOME は効かない。
      # override しないと pkgs.jre で動くので、lang.java の JDK を渡して揃える。
      jre = config.programs.java.package;

      # nvim-metals の serverProperties は -J 付きで metals に渡り、この wrapper では JVM に届かない。
      # そのため nvim 側は cmd を指定して何も足させず、ヒープなどを変えるときは extraJavaOpts を override する。
      #
      # Metals v2 は Java も扱え、Scala 中心で Java が混ざるプロジェクトには十分使える水準にある。
      # それでも今は nixpkgs の v1 系を使う。v2 は開いていない Scala のファイルを -sourcepath から読ませるが、
      # Scala 3 の compiler はそうして読んだ class を new なしで呼ぶと (Foo(...))、
      # 「Expected a term, but found a type」にする (scala/scala3#27714)。
      # 修正 (scala/scala3#27754) を含む Scala の版が出て、プロジェクトの版を上げたら v2 に戻す。
      # 戻すときは、下の metals を次の override に置き換える。v2 に要る JVM オプションは、
      # nixpkgs の wrapper が jar の metals-required-vm-options.txt から付ける。
      #
      #   (pkgs.metals.override { inherit jre; }).overrideAttrs (_: old: {
      #     version = "2.0.0-RC1";
      #     passthru = old.passthru // {
      #       deps = old.passthru.deps.overrideAttrs {
      #         outputHash = "sha256-upK1+pQmbA6ATYzwydxOg/6dipH+MBbr2UXgVDqng1U=";
      #       };
      #     };
      #   })
      #
      # v2 では、Gradle・Maven のプロジェクトを初めて開くと build server を聞かれるので「Use MBT」を選ぶ。
      # また、索引されるのは git が追跡しているファイルだけなので、新しいファイルは git add する。
      metals = pkgs.metals.override { inherit jre; };

      # metals (v1) は gradle の build を bloopInstall で取り込むが、gradle-bloop は configuration cache に
      # 対応しておらず、それを有効にしたプロジェクトでは取り込みが失敗する。
      # metals に gradleScript として渡し、bloopInstall のときだけ configuration cache を切る。
      # metals はプロジェクトの root で実行するので、そこの gradlew を優先する。
      metalsGradle = pkgs.writeShellApplication {
        name = "metals-gradle";
        text = ''
          if [ -x ./gradlew ]; then
            exec ./gradlew --no-configuration-cache "$@"
          fi
          exec gradle --no-configuration-cache "$@"
        '';
      };
    in
    {
      assertions = [
        {
          assertion = config.programs.java.enable;
          message = "lang.scala は lang.java の JDK を使うので、lang.java も import する";
        }
      ];

      # mill に JDK を自分で取得させず、wrapper が渡す JAVA_HOME を使わせる
      home.sessionVariables.MILL_JVM_VERSION = "system";

      home.packages = [
        (pkgs.sbt.override { inherit jre; })
        (pkgs.mill.override { inherit jre; })
        (pkgs.scala-cli.override { inherit jre; })
      ];
      programs.neovim.extraPackages = [
        metals
        metalsGradle
      ];
    };
}
