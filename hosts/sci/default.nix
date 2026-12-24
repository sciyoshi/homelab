{ pkgs, ... }:
{
  imports = [
    ./hardware.nix
    ./devices.nix
    ./rollback.nix
    ./backups.nix
    ../../nixos/profiles/desktop.nix
    ../../nixos/modules/nvidia.nix
    ../../nixos/modules/gaming.nix
    ../../nixos/modules/development.nix
    ../../nixos/services/comin.nix
    ../../nixos/services/monitoring/exporters.nix
    ../../nixos/services/home-assistant
  ];

  networking.hostName = "sci";
  nixpkgs.overlays = [ (import ../../overlays/llama-cpp.nix) ];
  system.stateVersion = "25.05";

  services.comin.machineId = "ccbcd2fb926b492494aa84e465aa92b8";
  homelab.monitoring.exporterIP = "100.106.60.118";

  sops.age = {
    keyFile = "/persist/var/lib/sops-nix/key.txt";
    generateKey = true;
    sshKeyPaths = [ ];
  };
  sops.gnupg.sshKeyPaths = [ ];

  # Bootstrap the first recipient before declaring any secrets. After that,
  # sops-nix generates the identity itself when the key file is absent.
  system.activationScripts.bootstrapSopsIdentity = ''
    key=/persist/var/lib/sops-nix/key.txt
    if [ ! -e "$key" ]; then
      ${pkgs.coreutils}/bin/install -d -m 0700 /persist/var/lib/sops-nix
      ${pkgs.age}/bin/age-keygen -pq -o "$key"
    fi
    ${pkgs.age}/bin/age-keygen -y "$key" > /run/sci-age-recipient.pub
    ${pkgs.coreutils}/bin/chmod 0644 /run/sci-age-recipient.pub
  '';

  services.sshd.enable = true;
  users.users.sciyoshi.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHza4EH8WS4lwVWhoLBPqAXv8u3rqGibpPRX5KCxoOwE samuel@cormier-iijima.com"
  ];

  homelab.homeAssistant.credentialsDirectory = "/persist/credentials";

  home-manager.users.sciyoshi = {
    imports = [
      ../../home/linux/local-llm.nix
      ../../home/linux/agents.nix
    ];
    home.packages = [ pkgs.rustic ];
    homelab.localLLM.dataRoot = "/srv/data";
    services.wpaperd = {
      enable = true;
      settings.any.path = "/srv/data/Content/Wallpapers";
    };
  };
}
