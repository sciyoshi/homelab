{ pkgs, lib, ... }:
{
  imports = [ ../nix-cache.nix ];

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # Put new user profiles and channel expressions in $XDG_STATE_HOME/nix
  # (profile and defexpr), instead of ~/.nix-profile and ~/.nix-defexpr.
  # Home Manager follows this setting too. No old profile/channel is imported;
  # the unused legacy link/directory can be removed after switching.
  nix.settings.use-xdg-base-directories = lib.mkDefault true;

  nixpkgs.config.allowUnfree = true;
  environment.systemPackages = lib.mkBefore [ pkgs.wget ];

  time.timeZone = lib.mkDefault "America/Toronto";
  i18n.defaultLocale = lib.mkDefault "en_CA.UTF-8";

  users.users.sciyoshi = {
    isNormalUser = true;
    description = "Samuel Cormier-Iijima";
    extraGroups = [ "wheel" ];
    shell = pkgs.zsh;
  };

  programs.zsh.enable = true;
}
