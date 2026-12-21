{ lib, ... }:
{
  imports = [
    ./base.nix
    ../desktop/applications.nix
    ../desktop/audio.nix
    ../desktop/fonts.nix
    ../desktop/networking.nix
    ../desktop/session.nix
  ];

  # Home Manager also follows this setting for profiles and channels.
  nix.settings.use-xdg-base-directories = lib.mkDefault true;
  time.timeZone = lib.mkDefault "America/Toronto";
  i18n.defaultLocale = lib.mkDefault "en_CA.UTF-8";

  users.users.sciyoshi = {
    description = "Samuel Cormier-Iijima";
    extraGroups = [ "networkmanager" ];
  };
  services.printing.enable = true;
  hardware.graphics.enable = true;

  home-manager.users.sciyoshi.imports = [ ../../home/linux/desktop.nix ];
}
