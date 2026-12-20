{ pkgs, ... }:
pkgs.mkShell {
  NIX_CONFIG = "experimental-features = nix-command flakes";

  nativeBuildInputs = with pkgs; [
    home-manager
    git
    nixfmt
    sops
    gnupg
    age
  ];
}
