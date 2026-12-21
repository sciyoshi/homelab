{ pkgs, ... }:
{
  imports = [
    ./hardware.nix
    ./devices.nix
    ./rollback.nix
    ../../nixos/profiles/desktop.nix
    ../../nixos/modules/nvidia.nix
    ../../nixos/modules/gaming.nix
    ../../nixos/modules/development.nix
    ../../nixos/services/home-assistant
  ];

  networking.hostName = "sci";
  system.stateVersion = "25.05";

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
