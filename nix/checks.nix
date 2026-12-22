{
  nixpkgs,
  nixos,
  darwin,
}:
let
  inherit (nixpkgs) lib;
  pkgs = nixpkgs.legacyPackages.x86_64-linux;
  monitoring = nixos.configurations.koi.config;
  # Deliberately reuse a label across hosts with different schedules.
  testBackups = import ../nixos/services/monitoring/backup-targets.nix pkgs {
    alpha.shared = {
      hour = null;
      extraUnits = [ "dump" ];
    };
    beta.shared = {
      hour = 3;
      extraUnits = [ ];
    };
  };
  linux =
    profile:
    nixos.mkHost {
      system = "x86_64-linux";
      host = {
        imports = [ profile ];
        networking.hostName = "profile-check";
        system.stateVersion = "26.11";
        boot.loader.systemd-boot.enable = true;
        fileSystems."/" = {
          device = "/dev/disk/by-label/root";
          fsType = "ext4";
        };
      };
    };
  desktop = linux ../nixos/profiles/desktop.nix;
  server = linux ../nixos/profiles/server.nix;
  mac = darwin.mkHost {
    system = "aarch64-darwin";
    host = {
      imports = [ ../darwin/profiles/workstation.nix ];
      system.stateVersion = 5;
      users.users.sciyoshi.uid = 501;
    };
  };

  # Force the full system evaluation, including Home Manager, without
  # making a profile check build the entire system closure.
  evaluate =
    name: system:
    builtins.seq system.drvPath (nixpkgs.legacyPackages.${system.system}.writeText name "ok");
in
{
  x86_64-linux.desktop-profile =
    let
      inherit (desktop) config;
      home = config.home-manager.users.sciyoshi;
    in
    assert config.services.greetd.enable;
    assert config.programs.niri.enable && config.programs.hyprland.enable;
    assert home.programs.waybar.enable && home.programs.firefox.enable;
    assert home.xdg.configFile ? "wofi/config";
    assert !(builtins.elem "nvidia" config.services.xserver.videoDrivers);
    assert !config.programs.steam.enable;
    assert !config.services.home-assistant.enable;
    assert !(home ? homelab.localLLM);
    evaluate "desktop-profile" config.system.build.toplevel;

  x86_64-linux.server-profile =
    let
      inherit (server) config;
    in
    assert config.services.openssh.enable;
    assert config.users.users.sciyoshi.shell == server.pkgs.zsh;
    assert builtins.elem server.pkgs.ripgrep config.environment.systemPackages;
    assert !config.services.tailscale.enable;
    assert !(config.services ? comin);
    assert !config.virtualisation.podman.enable && !config.virtualisation.docker.enable;
    assert !config.services.postgresql.enable && !config.services.mysql.enable;
    assert !(config.boot.initrd.systemd.services ? rollback);
    assert !config.services.xserver.enable && !config.services.greetd.enable;
    evaluate "server-profile" config.system.build.toplevel;

  aarch64-darwin.darwin-profile =
    let
      inherit (mac) config;
    in
    assert config.determinateNix.enable && config.homebrew.enable;
    assert !(config.services ? comin);
    assert !config.services.dnsmasq.enable;
    assert !(config ? homelab.development.colimaAddress);
    evaluate "darwin-profile" mac.system;

  x86_64-linux.backup-coverage =
    let
      scraped = [ monitoring.networking.hostName ] ++ monitoring.homelab.monitoring.peers;
      covered =
        host:
        let
          inherit (host) config;
          jobs = config.homelab.rustic.backups or { };
          node = config.services.prometheus.exporters.node;
        in
        jobs == { }
        || (
          builtins.elem config.networking.hostName scraped
          && node.enable
          && builtins.elem "textfile" node.enabledCollectors
          && builtins.elem "systemd" node.enabledCollectors
          && lib.all (job: lib.all (unit: builtins.hasAttr unit config.systemd.services) job.extraUnits) (
            builtins.attrValues jobs
          )
        );
    in
    assert lib.all (
      host:
      lib.assertMsg (covered host) "Check backup monitoring, scrape targets and prerequisite units on ${host.config.networking.hostName}"
    ) (builtins.attrValues nixos.configurations);
    pkgs.writeText "backup-coverage" "ok";

  x86_64-linux.monitoring-rules = pkgs.runCommand "monitoring-rules" { } ''
    ${pkgs.prometheus.cli}/bin/promtool check rules --lint-fatal ${lib.concatStringsSep " " monitoring.services.prometheus.ruleFiles}
    ln -s ${testBackups.rules} rules.yml
    cp ${../nixos/services/monitoring/rules.test.yml} rules.test.yml
    ${pkgs.prometheus.cli}/bin/promtool test rules rules.test.yml
    touch "$out"
  '';
}
