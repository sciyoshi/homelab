{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  knot = config.services.tangled.knot-rs;
  inherit (knot.settings.server) hostname listen_addr;
  wan = config.systemd.network.networks."10-wan".matchConfig.Name;
  sshPort = "2222";
  gitSSH = "-i ${wan} -m addrtype --dst-type LOCAL -p tcp --dport 22 -j DNAT --to-destination :${sshPort}";
  # Use the release's crate graph with our Rust toolchain. Upstream's
  # cargo-nix.nix enables fat LTO, which is costly on Koi's 4 GiB of RAM.
  crates = pkgs.callPackage "${inputs.tangled}/nix/Cargo.nix" { };
in
{
  imports = [
    ./caddy.nix
    "${inputs.tangled}/nix/modules/knot-rs.nix"
  ];

  sops.secrets.knot_master_key = { };
  sops.templates.knot_env = {
    content = ''
      KNOT_MASTER_KEY=${config.sops.placeholder.knot_master_key}
    '';
    restartUnits = [ "knot-rs.service" ];
  };

  services.tangled.knot-rs = {
    enable = true;
    openFirewall = false;
    package = crates.workspaceMembers.knot-server.build.overrideAttrs (old: {
      meta = (old.meta or { }) // {
        mainProgram = "knot-server";
      };
    });
    environmentFile = config.sops.templates.knot_env.path;
    settings = {
      server.listen_addr = "127.0.0.1:5555";
      server.ssh_listen_addr = "[::]:${sshPort}";
      git.object_format = "sha256";
      atproto.plc_directory = "https://plc.directory";
      xrpc = {
        trusted_proxy_header = "x-forwarded-for";
        trusted_proxies = [ "127.0.0.1" ];
      };
    };
  };

  # Tangled's clone URLs assume port 22. Translate only WAN traffic so
  # OpenSSH keeps tailnet port 22 and Knot sees the original client IP.
  # During initial enrollment the installer needs WAN port 22 for sshd.
  networking.firewall = lib.mkIf (!config.services.openssh.openFirewall) {
    extraCommands = ''
      ip46tables -t nat -A PREROUTING ${gitSSH}
      ip46tables -A nixos-fw -i ${wan} -p tcp --dport ${sshPort} -m conntrack --ctorigdstport 22 -j nixos-fw-accept
    '';
    extraStopCommands = ''
      ip46tables -t nat -D PREROUTING ${gitSSH} 2>/dev/null || true
    '';
  };

  # The first persistent mount can hide the directories created by tmpfiles.
  # systemd needs them in place before it sets up ReadWritePaths.
  systemd.services.knot-rs.serviceConfig = {
    StateDirectory = [
      "knot"
      "knot/repos"
      "knot/lfs"
    ];
    StateDirectoryMode = "0750";
  };
  environment.persistence."/persist".directories = [
    {
      directory = knot.stateDir;
      inherit (knot) user group;
      mode = "0750";
    }
  ];

  homelab.rustic.backups.tangled-knot = {
    repository = "primary";
    schedule = "hourly";
    paths = [ knot.stateDir ];
  };

  services.caddy = {
    openFirewall = true;
    virtualHosts.${hostname} = {
      useACMEHost = hostname;
      logFormat = null;
      extraConfig = "reverse_proxy ${listen_addr}";
    };
  };
  security.acme.certs.${hostname} = { };
  # The zone wildcard would otherwise send the DNS challenge to Netlify.
  systemd.services."acme-order-renew-${hostname}".environment.LEGO_DISABLE_CNAME_SUPPORT = "true";
}
