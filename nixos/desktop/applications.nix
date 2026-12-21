{
  pkgs,
  inputs,
  lib,
  config,
  ...
}:
{
  nixpkgs.overlays = [
    (import ../../overlays/herdr-app.nix inputs.nix-ai-tools)
    (import ../../overlays/chatgpt.nix)
  ];

  environment.systemPackages =
    with pkgs;
    lib.mkBefore [
      wget
      firefox
      # Relocate ~/.cursor/extensions for both CLI and desktop launches.
      # Extensions start fresh under XDG data. Cursor may still create
      # ~/.cursor/argv.json; --extensions-dir does not relocate that file.
      (code-cursor.override {
        commandLineArgs = "--extensions-dir ${config.home-manager.users.sciyoshi.xdg.dataHome}/cursor/extensions";
      })
      chatgpt
      chromium
      ghostty
      git
      vim
      vscode
      slack
      signal-desktop
      spotify
      tailscale
      wofi
      gparted
    ];
}
