{
  pkgs,
  lib,
  config,
  ...
}:
{
  imports = [
    ./browsers.nix
    ./waybar.nix
    ./wofi.nix
  ];

  home.packages = [
    pkgs.herdr-app
    pkgs.nixd
    (pkgs.zed-editor.overrideAttrs (_: {
      # Test compilation ignores the core limit and can exhaust this host's RAM.
      doCheck = false;
    }))
    pkgs.wl-clipboard # Copy device addresses from the Tailscale tray.
  ];

  # Match the package's signal.desktop so app-menu launches use the existing
  # GNOME keyring even though Electron does not recognize niri's desktop name.
  xdg.desktopEntries.signal = {
    name = "Signal";
    comment = "Private messaging from your desktop";
    exec = "signal-desktop --password-store=gnome-libsecret %U";
    icon = "signal-desktop";
    terminal = false;
    categories = [
      "Network"
      "InstantMessaging"
      "Chat"
    ];
    mimeType = [
      "x-scheme-handler/sgnl"
      "x-scheme-handler/signalcaptcha"
    ];
    settings.StartupWMClass = "signal";
  };

  # libX11 writes its Compose cache here instead of ~/.compose-cache.
  # The directory must exist before X clients start; old caches are disposable.
  home.sessionVariables.XCOMPOSECACHE = "${config.xdg.cacheHome}/X11/xcompose";
  home.activation.createXcomposeCache = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p ${lib.escapeShellArg config.home.sessionVariables.XCOMPOSECACHE}
  '';

  # PERF_CONFIG replaces ~/.perfconfig; buildid.dir redirects the regenerable
  # ~/.debug build-ID cache. Old cached binaries are not copied.
  home.sessionVariables.PERF_CONFIG = "${config.xdg.configHome}/perf/config";
  xdg.configFile."perf/config".text = ''
    [buildid]
      dir = ${config.xdg.cacheHome}/perf/buildid
  '';

  # libpulse clients read/create the cookie in XDG config rather than falling
  # back to ~/.pulse-cookie. The cookie stays mutable and is never in Nix.
  # Any existing XDG cookie is used as-is; the legacy cookie is not copied.
  xdg.configFile."pulse/client.conf".text = ''
    cookie-file = ${config.xdg.configHome}/pulse/cookie
  '';

  home.pointerCursor = {
    enable = true;
    # Keep Home Manager's XDG data/icons links and exported XCURSOR_PATH,
    # but stop generating the legacy ~/.icons compatibility copies.
    dotIcons.enable = false;
    package = pkgs.apple-cursor;
    name = "macOS";
    size = 20;
    gtk.enable = true;
    x11.enable = true;
  };

  # Relocate generated ~/.Xresources; Home Manager's xrdb invocation follows
  # this path. Manual loading: xrdb -merge ~/.config/X11/Xresources
  xresources.path = "${config.xdg.configHome}/X11/Xresources";

  services.wpaperd.settings.any = {
    duration = "30m";
    sorting = "random";
    mode = "center";
  };

  services.tailscale-systray.enable = true;
}
