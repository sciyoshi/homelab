{ config, lib, ... }:
let
  pds = config.services.tranquil-pds;
  inherit (pds.settings.server) hostname host port;
  aliases = [ "*.${hostname}" ];
in
{
  sops.secrets.cloudflare_dns_api_token = { };

  security.acme = {
    acceptTerms = true;
    defaults.email = "samuel@cormier-iijima.com";
    certs.${hostname} = {
      extraDomainNames = aliases;
      dnsProvider = "cloudflare";
      dnsResolver = "1.1.1.1:53";
      credentialFiles.CF_DNS_API_TOKEN_FILE = config.sops.secrets.cloudflare_dns_api_token.path;
    };
  };

  # The wildcard CNAME also matches _acme-challenge. Write the TXT record
  # directly at the challenge name so it overrides the wildcard.
  systemd.services."acme-order-renew-${hostname}".environment.LEGO_DISABLE_CNAME_SUPPORT = "true";

  services.caddy = {
    enable = true;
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

  environment.persistence = lib.mkIf (config.fileSystems ? "/persist") {
    "/persist".directories = [
      {
        directory = "/var/lib/acme";
        user = "acme";
        group = "acme";
      }
      {
        directory = config.services.caddy.dataDir;
        inherit (config.services.caddy) user group;
      }
    ];
  };
}
