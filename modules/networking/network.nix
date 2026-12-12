_:

{
  flake.modules.nixos.base =
    { config, pkgs, ... }:
    {
      users.users.${config.people.primaryUser}.extraGroups = [ "networkmanager" ];

      services.resolved.enable = true;
      services.resolved.settings.Resolve = {
        DNSOverTLS = "opportunistic";
        # LAN 内での名前解決のなりすましを避ける
        LLMNR = "no";
        MulticastDNS = "no";
      };

      networking = {
        # `#` 以降は DoT で証明書を検証するためのサーバー名
        nameservers = [
          "1.1.1.1#one.one.one.one"
          "8.8.8.8#dns.google"
        ];
        networkmanager = {
          enable = true;
          dns = "systemd-resolved";
        };
      };

      environment.systemPackages = [ pkgs.ethtool ];

      # r8169 は EEE でリンクが落ちる。RUN の時点では rename 済みなので $env{INTERFACE} ではなく $name を使う
      services.udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="net", DRIVERS=="r8169", RUN+="${pkgs.ethtool}/bin/ethtool --set-eee $name eee off"
      '';

      boot.kernelModules = [ "tcp_bbr" ];
      boot.kernel.sysctl = {
        "net.core.default_qdisc" = "cake";
        "net.ipv4.tcp_congestion_control" = "bbr";

        # QUIC と tailscale の UDP、遅延の大きい経路の upload のため。tcp_rmem の上限は既定で足りる
        "net.core.rmem_max" = 16777216;
        "net.core.wmem_max" = 16777216;
        "net.ipv4.tcp_wmem" = "4096 16384 16777216";
        # IPv4 は DS-Lite を通るので MTU が小さい。PMTU blackhole で止まらないようにする
        "net.ipv4.tcp_mtu_probing" = 1;
        "net.ipv4.tcp_slow_start_after_idle" = 0;
      };
    };
}
