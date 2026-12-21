{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./hardware.nix
    ./disko.nix
    ./rollback.nix
    ./networking.nix
    ../../nixos/profiles/server.nix
    # Preserve Comin's position ahead of the server administration packages.
    inputs.comin.nixosModules.comin
    ../../nixos/users.nix
    ../../nixos/modules/rustic
    ../../nixos/services/tranquil-pds.nix
  ];

  networking.hostName = "koi";
  system.stateVersion = "26.11";

  sops.defaultSopsFile = ../../secrets/koi.yaml;
  sops.age = {
    keyFile = "/persist/var/lib/sops-nix/key.txt";
    generateKey = true;
    sshKeyPaths = [ ];
  };
  sops.gnupg.sshKeyPaths = [ ];

  sops.secrets.rustic_primary_env = {
    sopsFile = ../../secrets/koi-rustic.env;
    format = "dotenv";
    key = "";
  };
  homelab.rustic.repositories.primary = {
    profile = ../../nixos/modules/rustic/primary.toml;
    environmentFile = config.sops.secrets.rustic_primary_env.path;
  };

  services.tranquil-pds.settings = {
    server.hostname = "pds.sciyoshi.com";
    email.from_address = "noreply@mail.sciyoshi.com";
    # Public recovery key for new did:plc accounts. Keep the private key offline.
    secrets.plc_rotation_key = "did:key:zDnaeSwDb4HpLKveBwuHc3Kcbb2Gddy9aH4iGjYnw38hqjFY1";
  };

  # SSH forwards Ghostty's TERM; shells and TUIs need its terminal definition.
  environment.systemPackages = [ pkgs.ghostty.terminfo ];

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
    machineId = "899a8a78015347778dea717fad5ad49f";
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
      # Leave room for SSH and other services on this 4 GiB VPS.
      # These limits cover Comin and its evaluator, not nix-daemon builders.
      MemoryMax = "2G";
      MemorySwapMax = "256M";
      OOMPolicy = "kill";
      RestartSec = "30s";
    };
  };

  services.openssh = {
    # networking.nix trusts tailscale0. Keep port 22 closed on the WAN.
    openFirewall = false;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowAgentForwarding = true;
    };
  };
  users.users.root.initialHashedPassword = lib.mkForce null;
  users.users.root.hashedPassword = "!";
  users.users.sciyoshi.initialHashedPassword = lib.mkForce null;
  users.users.sciyoshi.hashedPassword = "!";
  security.sudo.enable = false;
  security.sudo-rs = {
    enable = true;
    wheelNeedsPassword = false;
  };

  boot.tmp.cleanOnBoot = true;
  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
}
