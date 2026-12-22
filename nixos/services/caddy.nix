{ config, lib, ... }:
{
  sops.secrets.cloudflare_dns_api_token = { };

  security.acme = {
    acceptTerms = true;
    defaults = {
      email = "samuel@cormier-iijima.com";
      dnsProvider = "cloudflare";
      dnsResolver = "1.1.1.1:53";
      credentialFiles.CF_DNS_API_TOKEN_FILE = config.sops.secrets.cloudflare_dns_api_token.path;
    };
  };

  services.caddy = {
    enable = true;
    # NixOS ACME manages certificates. Keep Caddy's HTTP redirects.
    globalConfig = "auto_https disable_certs";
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
