{
  config,
  lib,
  ...
}:
let
  inherit (config.services.grafana.settings.server) domain http_addr http_port;
  inherit (config.homelab.monitoring) tailnetIP;
in
{
  imports = [ ../caddy.nix ];

  options.homelab.monitoring.tailnetIP = lib.mkOption {
    type = lib.types.str;
    description = "Tailscale IPv4 address for Grafana's HTTPS listener.";
  };

  config = {
    # Keep other Caddy sites available before tailscale0 gets its IP.
    boot.kernel.sysctl."net.ipv4.ip_nonlocal_bind" = 1;
    services.caddy.virtualHosts.${domain} = {
      listenAddresses = [ tailnetIP ];
      useACMEHost = domain;
      logFormat = null;
      extraConfig = ''
        @outside not remote_ip 100.64.0.0/10
        respond @outside 403
        reverse_proxy ${http_addr}:${toString http_port}
      '';
    };

    security.acme.certs.${domain} = { };
    # The zone wildcard points at Netlify, including the challenge name.
    systemd.services."acme-order-renew-${domain}".environment.LEGO_DISABLE_CNAME_SUPPORT = "true";
  };
}
