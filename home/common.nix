{
  pkgs,
  config,
  lib,
  ...
}:
{
  home.packages =
    with pkgs;
    lib.optionals (!stdenv.hostPlatform.isAarch64 || stdenv.hostPlatform.isDarwin) [
      aws-vault
      just
      kubectl
      kubectx
      pinentry-curses
    ];

  programs.gpg = {
    enable = true;
    # Start a new keyring under XDG data instead of ~/.gnupg. Home Manager
    # exports GNUPGHOME, creates this directory with mode 0700, and shares
    # this path with its gpg-agent module if that is enabled later.
    homedir = "${config.xdg.dataHome}/gnupg";
  };

  # Vim reads this XDG vimrc and writes fresh state instead of ~/.viminfo.
  # Keep the usual defaults; no legacy viminfo is imported.
  xdg.configFile."vim/vimrc".text = ''
    source $VIMRUNTIME/defaults.vim
    call mkdir('${config.xdg.stateHome}/vim', 'p', 0700)
    let &viminfofile = '${config.xdg.stateHome}/vim/viminfo'
  '';

  programs.ssh.enable = true;
  programs.ssh.enableDefaultConfig = false;
  programs.ssh.settings."*" = {
    ForwardAgent = true;
    SendEnv = [ "ZELLIJ" ];
    IdentityAgent =
      if pkgs.stdenv.hostPlatform.isDarwin then
        "\"~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock\""
      else
        null;
  };
}
