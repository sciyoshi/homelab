{ config, ... }:
let
  # The same development zone is used on macOS.
  domain = "sci.fellow.dev";
in
{
  # Route only this zone to the loopback dnsmasq instance.
  services.resolved.enable = true;
  systemd.network.wait-online.enable = false;
  systemd.services."systemd-networkd-wait-online".enable = false;
  systemd.network.enable = true;

  systemd.network.networks."30-${config.networking.hostName}-split" = {
    matchConfig.Name = "lo";
    dns = [ "127.0.0.1" ];
    domains = [ "~${domain}" ];
    linkConfig.RequiredForOnline = "no";
  };

  services.dnsmasq = {
    enable = true;
    settings = {
      address = [
        "/${domain}/127.0.0.1"
        "/${domain}/::1"
      ];
      local = "/${domain}/";
      no-resolv = true;
      listen-address = "127.0.0.1,::1";
      bind-interfaces = true;
      txt-record = "${domain},SOA,ns.${domain}. hostmaster.${domain}. 1 3600 600 86400 60";
      host-record = "ns.${domain},127.0.0.1,::1";
    };
  };
}
