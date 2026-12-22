{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [ inputs.comin.nixosModules.comin ];

  # Use Comin's default main and testing-<hostname> branches on both remotes.
  # Eligible local testing commits take precedence over GitHub testing commits.
  services.comin = {
    enable = true;
    # Go's proxy redirects large modules to storage that returns 403 over
    # OVH IPv6. The pipe allows a direct fetch on 403, preserving vendorHash.
    package = inputs.comin.packages.${pkgs.stdenv.hostPlatform.system}.comin.overrideAttrs (old: {
      passthru = old.passthru // {
        overrideModAttrs = _: prev: {
          preBuild = prev.preBuild + ''
            export GOPROXY='https://proxy.golang.org|direct'
          '';
        };
      };
    });
    exporter.listen_address = "127.0.0.1";
    grpc.unix_socket_group = "wheel";
    remotes = [
      {
        name = "local";
        url = "/home/sciyoshi/.setup";
        poller.period = 5;
      }
      {
        name = "origin";
        url = "https://github.com/sciyoshi/homelab.git";
        poller.period = 300;
      }
    ];
  };
  systemd.services.comin = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    unitConfig.RequiresMountsFor = [
      "/home/sciyoshi/.setup"
      "/var/lib/comin"
    ];
    serviceConfig = {
      StateDirectory = "comin";
      # Comin sets this mode itself at startup.
      StateDirectoryMode = "0755";
      RestartSec = "30s";
    };
  };

  environment.persistence = lib.mkIf (config.fileSystems ? "/persist") {
    "/persist".directories = [ "/var/lib/comin" ];
  };
}
