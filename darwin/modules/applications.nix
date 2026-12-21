# Common workstation applications and utilities installed through Nix. GUI
# applications from Homebrew are in homebrew.nix; Herdr is in home/darwin.
{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.cachix
    pkgs.nixfmt
    pkgs.nil
    pkgs.ffmpeg
    pkgs.less
    pkgs.ghostty-bin
    pkgs._1password-cli
    pkgs.gogcli
  ];
}
