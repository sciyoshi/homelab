# Everything expected on any personal Mac. Hosts add optional modules such as
# ../modules/development.nix and ../modules/comin.nix, and supply the state
# version and user ID.
{ inputs, lib, ... }:
{
  imports = [
    ../modules/determinate.nix
    ../modules/defaults.nix
    ../modules/homebrew.nix
    ../modules/applications.nix
    ../modules/fonts.nix
    ../modules/login-environment.nix
  ];

  nixpkgs.config.allowUnfree = true;
  nixpkgs.overlays = [
    (import ../../overlays/herdr-app.nix inputs.nix-ai-tools)
    (_: prev: {
      direnv = prev.direnv.overrideAttrs (_: {
        doCheck = false;
      });
    })
  ];

  system.primaryUser = lib.mkDefault "sciyoshi";
  users.users.sciyoshi = {
    name = "sciyoshi";
    home = "/Users/sciyoshi";
  };
  programs.zsh.enable = true;

  documentation.enable = lib.mkDefault false;

  home-manager.users.sciyoshi.imports = [ ../../home/darwin ];
}
