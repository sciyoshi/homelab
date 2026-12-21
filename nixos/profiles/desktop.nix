{
  imports = [
    ../desktop/applications.nix
    ../desktop/audio.nix
    ../desktop/fonts.nix
    ../desktop/networking.nix
    ../desktop/session.nix
    # Nix merges these imports in reverse order. Keep base packages first.
    ./base.nix
  ];

  users.users.sciyoshi.extraGroups = [ "networkmanager" ];
  services.printing.enable = true;
  hardware.graphics.enable = true;

  home-manager.users.sciyoshi.imports = [ ../../home/linux/desktop.nix ];
}
