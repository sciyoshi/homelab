pkgs: jobsByHost:
let
  inherit (pkgs) lib;
  jobs = lib.concatLists (
    lib.mapAttrsToList (
      host:
      lib.mapAttrsToList (
        name: job: {
          inherit host name;
          daily = job.hour != null;
          units = [ "rustic-${name}" ] ++ job.extraUnits;
        }
      )
    ) jobsByHost
  );
  unitPattern =
    targets:
    "(${
      lib.concatMapStringsSep "|" lib.escapeRegex (lib.concatMap (job: job.units) targets)
    })[.]service";

  # Match both labels even when hosts reuse a snapshot label on different schedules.
  series = job: ''rustic_last_success_timestamp_seconds{host="${job.host}",backup="${job.name}"}'';
  union =
    select: targets:
    if targets == [ ] then "vector(0) > 0" else lib.concatMapStringsSep " or " select targets;
  age = targets: "time() - (${union series targets})";
  missing = union (job: "absent(${series job})");
  failed =
    job:
    ''node_systemd_unit_state{job="node",host="${job.host}",name=~${
      builtins.toJSON (unitPattern [ job ])
    },state="failed"} == 1'';

  hourly = builtins.filter (job: !job.daily) jobs;
  daily = builtins.filter (job: job.daily) jobs;
  hourlyMinutes = 90;
  dailyHours = 36;
  hourlySeconds = hourlyMinutes * 60;
  dailySeconds = dailyHours * 3600;
  hourlyAge = age hourly;
  dailyAge = age daily;
in
{
  inherit
    hourlyAge
    dailyAge
    hourlySeconds
    dailySeconds
    ;
  unitPattern = unitPattern jobs;

  rules = pkgs.replaceVars ./rules.yml.in {
    inherit hourlyAge dailyAge;
    failed = union failed jobs;
    hourlyMissing = missing hourly;
    dailyMissing = missing daily;
    hourlyMinutes = toString hourlyMinutes;
    hourlySeconds = toString hourlySeconds;
    dailyHours = toString dailyHours;
    dailySeconds = toString dailySeconds;
  };
}
