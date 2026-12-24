{
  config,
  pkgs,
  ...
}:
let
  home = config.users.users.sciyoshi.home;
  projects = "${home}/workspace/projects";
in
{
  imports = [
    ../../nixos/modules/rustic
    ../../nixos/services/monitoring/backup.nix
  ];

  sops.secrets.rustic_primary_env = {
    sopsFile = ../../secrets/sci-rustic.env;
    format = "dotenv";
    key = "";
  };

  homelab.rustic.repositories.primary = {
    profile = ../../nixos/modules/rustic/primary.toml;
    environmentFile = config.sops.secrets.rustic_primary_env.path;
  };

  homelab.rustic.backups.personal = {
    repository = "primary";
    minute = 20;
    paths = [
      "${home}/Desktop"
      "${home}/Documents"
      "/srv/data/Content/home"
      projects
    ];

    # Keep ignored notes and untracked work. A local marker can opt a
    # directory out without adding project-specific rules to the host.
    excludeIfPresent = [
      "CACHEDIR.TAG"
      ".nobackup"
    ];
    globs = [
      "**"
      "!${projects}/**/{node_modules,.venv,.direnv,.cache,*.avd}/"
      "!${projects}/**/{__pycache__,.pytest_cache,.mypy_cache,.ruff_cache}/"
      "!${projects}/**/{.env,.env.local,.env.*.local}"
      # Browser profiles created by development tools can contain session data.
      "!${projects}/**/{Cookies,Login Data,Local State}"
      "!${projects}/**/{Cookies,Login Data}-{journal,wal,shm}"
      # Keep refs even when a branch name looks like a build directory.
      "**/.git/**"
    ];
  };

  systemd.services.rustic-personal = {
    serviceConfig = {
      Nice = 10;
      IOSchedulingClass = "idle";
    };
    preStart = ''
      ${pkgs.util-linux}/bin/mountpoint -q /srv/data
    '';
  };
  systemd.timers.rustic-personal.timerConfig.Persistent = true;
}
