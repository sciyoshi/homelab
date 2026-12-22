{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.services.grafana.settings.server) domain http_addr http_port;
  inherit (config.homelab.monitoring) tailnetIP;
  token = config.sops.secrets.cloudflare_dns_api_token.path;
in
{
  imports = [ ../caddy.nix ];

  options.homelab.monitoring.tailnetIP = lib.mkOption {
    type = lib.types.str;
    description = "Tailscale IPv4 address for Grafana's listener and DNS record.";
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

    # Reconcile just the DNS-only A record at activation, without public IP detection.
    systemd.services.grafana-dns = {
      description = "Point Grafana at the Tailscale address";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      environment = {
        CLOUDFLARE_API_TOKEN_FILE = "/run/credentials/grafana-dns.service/token";
        DOMAINS = domain;
        IP4_PROVIDER = "static:${tailnetIP}";
        IP6_PROVIDER = "none";
        PROXIED = "false";
        UPDATE_CRON = "@once";
      };
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        DynamicUser = true;
        LoadCredential = "token:${token}";
        ExecStart = lib.getExe pkgs.cloudflare-ddns;
        Restart = "on-failure";
        RestartSec = "5min";
      };
    };
    sops.secrets.cloudflare_dns_api_token.restartUnits = [ "grafana-dns.service" ];
  };
}
