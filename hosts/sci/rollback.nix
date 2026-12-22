{
  config,
  pkgs,
  lib,
  ...
}:
{
  # Root resets at boot, so sudo cannot remember having shown its lecture.
  security.sudo.extraConfig = ''
    Defaults lecture = never
  '';

  users.users.sciyoshi.hashedPasswordFile = "/persist/passwords/sciyoshi";

  # The initrd needs the persisted login hash before it can safely discard root.
  # Boot no-rollback to repair it. See docs/sci.md.
  boot.initrd.systemd.services.rollback = {
    description = "Restore the empty Btrfs root";
    unitConfig = {
      DefaultDependencies = false;
      ConditionKernelCommandLine = "!impermanence.disable=1";
    };
    after = [
      "local-fs-pre.target"
      "initrd-root-device.target"
    ];
    before = [ "sysroot.mount" ];
    requiredBy = [ "sysroot.mount" ];
    path = [
      pkgs.btrfs-progs
      pkgs.coreutils
      pkgs.util-linux
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      set -euo pipefail
      top=/btrfs-tmp
      mkdir -p "$top"
      mount -t btrfs -o subvolid=5 ${config.fileSystems."/".device} "$top"
      trap 'umount "$top"' EXIT

      # Validate both targets before deleting anything. Never follow symlinks.
      test ! -L "$top/blank"
      btrfs subvolume show "$top/blank" >/dev/null
      test "$(btrfs property get -ts "$top/blank" ro)" = "ro=true"
      # A missing password hash must not destroy the installed root.
      test -s "$top/persist/passwords/sciyoshi"

      test ! -L "$top/root"
      if [ -e "$top/root" ]; then
        btrfs subvolume show "$top/root" >/dev/null
        # Native recursion avoids parsing human-readable subvolume paths.
        btrfs subvolume delete --recursive "$top/root"
      fi
      btrfs subvolume snapshot "$top/blank" "$top/root"
    '';
  };

  specialisation.no-rollback.configuration.boot.kernelParams = [
    "impermanence.disable=1"
  ];

  environment.persistence."/persist" = {
    hideMounts = true;
    # Keep the two Tailscale identities together before the log and service mounts.
    directories = lib.mkMerge [
      (lib.mkBefore [
        "/etc/NetworkManager/system-connections"
        "/var/lib/NetworkManager"
        "/var/lib/bluetooth"
        "/var/lib/nixos"
        "/var/lib/tailscale"
      ])
      [ "/var/log" ]
    ];
    files = [
      "/etc/machine-id"
      "/etc/ssh/ssh_host_ed25519_key"
      "/etc/ssh/ssh_host_ed25519_key.pub"
      "/etc/ssh/ssh_host_rsa_key"
      "/etc/ssh/ssh_host_rsa_key.pub"
    ];
  };
}
