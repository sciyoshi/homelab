let
  mountOptions = [
    "compress=zstd"
    "noatime"
  ];
in
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/sda";
    content = {
      type = "gpt";
      partitions = {
        bios = {
          size = "1M";
          type = "EF02";
          priority = 1;
        };
        ESP = {
          size = "1G";
          type = "EF00";
          priority = 2;
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        system = {
          size = "100%";
          content = {
            type = "btrfs";
            extraArgs = [
              "-L"
              "koi-btrfs"
            ];
            subvolumes = {
              root = {
                mountpoint = "/";
                inherit mountOptions;
              };
              home = {
                mountpoint = "/home";
                inherit mountOptions;
              };
              nix = {
                mountpoint = "/nix";
                inherit mountOptions;
              };
              persist = {
                mountpoint = "/persist";
                inherit mountOptions;
              };
            };
            # Run before installation populates root; never snapshot a live root.
            postCreateHook = ''
              (
                top=$(mktemp -d)
                mount -t btrfs -o subvolid=5 /dev/disk/by-label/koi-btrfs "$top"
                trap 'umount "$top"; rmdir "$top"' EXIT
                if [ ! -e "$top/blank" ]; then
                  btrfs subvolume snapshot -r "$top/root" "$top/blank"
                fi
              )
            '';
          };
        };
      };
    };
  };
  fileSystems."/persist".neededForBoot = true;
  fileSystems."/home".neededForBoot = true;
}
