# macOS user preferences, imported by darwin/profiles/workstation.nix.
{
  config,
  lib,
  pkgs,
  ...
}:
{
  # mkAfter keeps the position this had as a host-level definition, so the
  # Home Manager generation is unchanged by the move.
  home.packages = lib.mkAfter [ pkgs.herdr-app ];
  # Hunk falls back to ~/.hunk for its broker runtime files when
  # XDG_RUNTIME_DIR is unset, which is always the case on macOS.
  home.sessionVariables.HUNK_RUNTIME_DIR = "${config.xdg.stateHome}/hunk/runtime";
}
