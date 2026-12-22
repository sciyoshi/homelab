# Optional Comin deployment. Importing this module enables the daemon; the
# host supplies services.comin.hostname. See docs/deployment.md for setup.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  # Holds macOS Full Disk Access. Activation replaces it only when
  # overlays/comin-launcher.c changes, which requires a new grant.
  launcher = "/usr/local/libexec/comin-launcher";
in
{
  imports = [ inputs.comin.darwinModules.comin ];

  # Eligible local testing-<hostname> commits take precedence over GitHub.
  services.comin = {
    enable = true;
    package = inputs.comin.packages.${pkgs.stdenv.hostPlatform.system}.comin;
    exporter.listen_address = "127.0.0.1";
    # macOS has no Linux-style users group; allow this Mac's administrators.
    grpc.unix_socket_group = "admin";
    remotes = [
      {
        name = "local";
        url = "${config.users.users.sciyoshi.home}/.setup";
        poller.period = 5;
      }
      {
        name = "origin";
        url = "https://github.com/sciyoshi/homelab.git";
        poller.period = 300;
      }
    ];
  };
  # Comin's upstream module reads nix.package, which Determinate disables.
  # Legacy activate-user needs grep before the main activation script sets PATH.
  launchd.daemons.comin.serviceConfig.EnvironmentVariables = lib.mkForce {
    PATH = lib.concatStringsSep ":" [
      (lib.makeBinPath [
        "/nix/var/nix/profiles/default"
        pkgs.git
        pkgs.openssh
      ])
      "/usr/bin"
      "/bin"
      "/usr/sbin"
      "/sbin"
    ];
  };
  # Full Disk Access for ad-hoc signed binaries follows their code hash, so each
  # Comin store path change dropped the grant. Run Comin under a launcher at a
  # fixed path that is replaced only when its source changes; macOS attributes
  # Comin's file access to it. Grant Full Disk Access to the launcher once.
  launchd.daemons.comin.serviceConfig.ProgramArguments = lib.mkForce [
    "/bin/sh"
    "-c"
    "/bin/wait4path /nix/store && exec ${launcher} ${config.launchd.daemons.comin.command}"
  ];
  system.activationScripts.preActivation.text =
    let
      source = ../../overlays/comin-launcher.c;
      sourceHash = builtins.hashFile "sha256" source;
      build = pkgs.runCommandCC "comin-launcher" { } ''
        mkdir -p $out/bin
        $CC -O2 -Wall -Werror -o $out/bin/comin-launcher ${source}
      '';
    in
    # Stay ahead of nix-darwin's own pre-activation steps, as before the split.
    lib.mkBefore ''
      if [ ! -x ${launcher} ] || [ "$(cat ${launcher}.source 2>/dev/null)" != ${sourceHash} ]; then
        echo "installing ${launcher}; grant it Full Disk Access" >&2
        mkdir -p /usr/local/libexec
        install -o root -g wheel -m 0755 ${build}/bin/comin-launcher ${launcher}.tmp
        mv -f ${launcher}.tmp ${launcher}
        echo ${sourceHash} > ${launcher}.source
      fi
    '';
}
