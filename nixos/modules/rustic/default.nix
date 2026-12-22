{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.homelab.rustic;
  repository = types.submodule {
    options = {
      profile = mkOption {
        type = types.path;
        description = "Public Rustic TOML profile for this repository.";
      };
      environmentFile = mkOption {
        type = types.externalPath;
        description = "Root-only systemd environment file with S3 credentials and RUSTIC_PASSWORD.";
      };
    };
  };
  backup = types.submodule {
    options = {
      repository = mkOption {
        type = types.enum (builtins.attrNames cfg.repositories);
        description = "Name of the Rustic repository.";
      };
      paths = mkOption {
        type = types.nonEmptyListOf types.externalPath;
        description = "Absolute paths to include together in each snapshot.";
      };
      globs = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Optional Rustic --glob patterns for files under the source paths.";
      };
      schedule = mkOption {
        type = types.str;
        description = "systemd calendar expression for this job.";
      };
    };
  };

  # A job name is also its snapshot label. Submit all absolute paths in one
  # snapshot so recovery can use a single ID. Keep the expected jobs in
  # services/monitoring/backup-targets.nix in sync when renaming or moving one.
  backupService =
    name: job:
    let
      globArgs = lib.concatMap (glob: [
        "--glob"
        glob
      ]) job.globs;
    in
    lib.nameValuePair "rustic-${name}" {
      description = "Back up ${name} to Rustic repository ${job.repository}";
      startAt = job.schedule;
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      unitConfig.RequiresMountsFor = job.paths;
      environment = {
        AWS_EC2_METADATA_DISABLED = "true";
        AWS_CONFIG_FILE = "/dev/null";
        AWS_SHARED_CREDENTIALS_FILE = "/dev/null";
      };
      serviceConfig = {
        Type = "oneshot";
        EnvironmentFile = cfg.repositories.${job.repository}.environmentFile;
        CacheDirectory = "rustic";
        CacheDirectoryMode = "0700";
        UMask = "0077";
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        PrivateTmp = true;
      };
      script = ''
        set -eu
        : "''${AWS_ACCESS_KEY_ID:?}" "''${AWS_SECRET_ACCESS_KEY:?}" "''${RUSTIC_PASSWORD:?}"
        for source in ${lib.escapeShellArgs job.paths}; do
          if ! test -r "$source"; then
            echo "Missing or unreadable backup source: $source" >&2
            exit 1
          fi
        done
        exec ${lib.getExe pkgs.rustic} -P ${lib.escapeShellArg "/etc/rustic/${job.repository}"} \
          --cache-dir "$CACHE_DIRECTORY" --no-progress backup \
          --label ${lib.escapeShellArg name} ${lib.escapeShellArgs (globArgs ++ job.paths)}
      '';
    };
in
{
  options.homelab.rustic = {
    repositories = mkOption {
      type = types.attrsOf repository;
      default = { };
      description = "Rustic profiles shared by the backup jobs on this host.";
    };
    backups = mkOption {
      type = types.attrsOf backup;
      default = { };
      description = "Scheduled backups keyed by snapshot label.";
    };
  };

  config = {
    environment.etc = lib.mapAttrs' (
      name: repo: lib.nameValuePair "rustic/${name}.toml" { source = repo.profile; }
    ) cfg.repositories;
    systemd.services = lib.mapAttrs' backupService cfg.backups;
  };
}
