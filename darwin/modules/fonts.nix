{ pkgs, ... }:
{
  fonts = {
    packages = with pkgs; [
      fira-code
      fira-code-symbols
      noto-fonts
      victor-mono
      nerd-fonts.victor-mono
      nerd-fonts.fira-code
      monaspace
    ];
  };
}
