{
  config,
  lib,
  pkgs,
  ...
}:
let
  tailnetIPv4 = "100.102.219.23";
  tailnetIPv6 = "fd7a:115c:a1e0::ad3a:db18";
  publicAddresses = [
    "149.56.135.22"
    "[2607:5300:205:200::b755]"
  ];
in
{
  imports = [
    ./hardware.nix
    ./disko.nix
    ./rollback.nix
    ./networking.nix
    ../../nixos/profiles/server.nix
    # Preserve Comin's position ahead of the server administration packages.
    ../../nixos/services/comin.nix
    ../../nixos/users.nix
    ../../nixos/modules/rustic
    ../../nixos/services/tranquil-pds.nix
    ../../nixos/services/tangled-knot.nix
    ../../nixos/services/monitoring/exporters.nix
    ../../nixos/services/monitoring/backup.nix
    ../../nixos/services/monitoring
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

  services.tangled.knot-rs.settings = {
    server = {
      hostname = "git.sciyoshi.com";
      admins = [ "did:plc:ukqg7v5okmumzir7hr6re6jo" ]; # sciyoshi.com
    };
    contact.email = config.security.acme.defaults.email;
  };

  # Keep the public services and tailnet-only Grafana on separate HTTPS sockets.
  services.caddy.virtualHosts."pds.sciyoshi.com".listenAddresses = publicAddresses;
  services.caddy.virtualHosts."git.sciyoshi.com".listenAddresses = publicAddresses;
  services.grafana.settings.server.domain = "grafana.sciyoshi.com";
  homelab.monitoring = {
    tailnetIP = tailnetIPv4;
    peers = [
      "scilo"
      "sci"
    ];
    emailFrom = config.services.tranquil-pds.settings.email.from_address;
  };

  # SSH forwards Ghostty's TERM; shells and TUIs need its terminal definition.
  environment.systemPackages = [ pkgs.ghostty.terminfo ];

  services.comin.machineId = "899a8a78015347778dea717fad5ad49f";
  systemd.services.comin.serviceConfig = {
    # Leave room for SSH and other services on this 4 GiB VPS.
    # These limits cover Comin and its evaluator, not nix-daemon builders.
    MemoryMax = "2G";
    MemorySwapMax = "256M";
    OOMPolicy = "kill";
  };

  # Allow sshd to start before tailscale0 has its addresses.
  # Grafana also sets the IPv4 value while monitoring runs here.
  boot.kernel.sysctl."net.ipv4.ip_nonlocal_bind" = lib.mkDefault 1;
  boot.kernel.sysctl."net.ipv6.ip_nonlocal_bind" = 1;
  services.openssh = {
    openFirewall = false;
    # The temporary installer enables public OpenSSH for Tailscale enrollment.
    listenAddresses = lib.mkIf (!config.services.openssh.openFirewall) [
      { addr = tailnetIPv4; }
      { addr = tailnetIPv6; }
    ];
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
