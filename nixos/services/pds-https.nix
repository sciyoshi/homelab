{ config, ... }:
let
  pds = config.services.tranquil-pds;
  inherit (pds.settings.server) hostname host port;
  aliases = [ "*.${hostname}" ];
in
{
  imports = [ ./caddy.nix ];
  security.acme.certs.${hostname}.extraDomainNames = aliases;

  # The wildcard CNAME also matches _acme-challenge. Write the TXT record
  # directly at the challenge name so it overrides the wildcard.
  systemd.services."acme-order-renew-${hostname}".environment.LEGO_DISABLE_CNAME_SUPPORT = "true";

  services.caddy = {
    openFirewall = true;
    virtualHosts.${hostname} = {
      serverAliases = aliases;
      useACMEHost = hostname;
      # Avoid writing OAuth query parameters to the access log.
      logFormat = null;
      extraConfig =
        if pds.enable then
          ''
            respond /metrics 404
            reverse_proxy ${host}:${toString port}
          ''
        else
          ''respond "Service unavailable" 503'';
    };
  };
}
