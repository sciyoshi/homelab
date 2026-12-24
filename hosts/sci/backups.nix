{
  config,
  pkgs,
  ...
}:
let
  home = config.users.users.sciyoshi.home;
  projects = "${home}/workspace/projects";
  credentials = config.homelab.homeAssistant.credentialsDirectory;
  lowPriority = {
    Nice = 10;
    IOSchedulingClass = "idle";
  };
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

  # Keep the automation stack online. Read its live state together and
  # explicitly select the two credentials needed to reconnect integrations.
  homelab.rustic.backups.services = {
    repository = "primary";
    hour = 4;
    minute = 40;
    paths = [
      "/persist${config.services.home-assistant.configDir}"
      "/persist/var/lib/thread"
      "/persist/var/lib/matter-server"
      "/persist/var/lib/eufy-security"
      "/persist/var/lib/bluetooth"
      "${credentials}/google-home.json"
      "${credentials}/eufy-security.json"
    ];
  };

  systemd.services.rustic-personal = {
    serviceConfig = lowPriority;
    preStart = ''
      ${pkgs.util-linux}/bin/mountpoint -q /srv/data
    '';
  };
  systemd.services.rustic-services.serviceConfig = lowPriority;

  # Preserve systemd's last-run timestamps across root rollback so missed
  # backups can catch up when sci boots.
  environment.persistence."/persist".directories = [ "/var/lib/systemd/timers" ];
  systemd.timers.rustic-personal.timerConfig.Persistent = true;
  systemd.timers.rustic-services.timerConfig.Persistent = true;
}
