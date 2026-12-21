{ lib, config, ... }:
{
  programs.firefox = {
    enable = true;
    # Keep the NixOS package; managing only the profile also avoids Home
    # Manager creating an unused ~/.mozilla/native-messaging-hosts directory.
    package = null;
    # Override the legacy default selected by home.stateVersion = "22.11".
    # Firefox 147+ uses this XDG config directory for a fresh profile.
    # One-time cleanup after closing Firefox: rm -rf ~/.mozilla
    # An existing ~/.mozilla wins over XDG; no profile data is imported here.
    configPath = "${config.xdg.configHome}/mozilla/firefox";
    profiles.default.isDefault = true;
    # Leave Ctrl+. available for Multi-Account Containers.
    profiles.default.settings."widget.gtk.native-emoji-dialog" = false;
  };

  # Chromium 146+ defaults to ~/.local/share/pki/nssdb for its NSS database.
  # No environment override is needed with our default XDG data location.
  # After closing Chromium/Electron apps, discard the preferred legacy DB:
  #   rm -rf ~/.pki
  # Older Electron apps may still recreate ~/.pki; no certificates are copied.
  home.activation.createNssDatabaseDirectory = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -m 0700 -p ${lib.escapeShellArg "${config.xdg.dataHome}/pki/nssdb"}
  '';
}
