{ config, ... }:
{
  networking.useDHCP = false;
  networking.useNetworkd = true;
  systemd.network.networks."10-wan" = {
    matchConfig.Name = "ens3";
    networkConfig = {
      DHCP = "ipv4";
      IPv6AcceptRA = false;
      LinkLocalAddressing = "ipv6";
    };
    address = [ "2607:5300:205:200::b755/128" ];
    routes = [
      {
        Gateway = "2607:5300:205:200::1";
        GatewayOnLink = true;
      }
    ];
    dhcpV4Config.UseMTU = true;
    linkConfig.RequiredForOnline = "routable";
  };
  services.resolved = {
    enable = true;
    settings.Resolve = {
      LLMNR = "no";
      MulticastDNS = "no";
    };
  };
  networking.firewall = {
    allowPing = true;
    checkReversePath = "loose";
    trustedInterfaces = [ "tailscale0" ];
    allowedUDPPorts = [ config.services.tailscale.port ];
  };
  services.tailscale.enable = true;
}
