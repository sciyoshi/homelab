{ pkgs, lib, ... }:
{
  home-manager.users.sciyoshi.imports = [ ../../home/linux/gaming.nix ];

  environment.systemPackages =
    with pkgs;
    lib.mkBefore [
      (wineWow64Packages.full.override {
        wineRelease = "staging";
        mingwSupport = true;
      })
      winetricks
      lutris
      umu-launcher
    ];

  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
  };
}
