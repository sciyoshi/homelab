# Build and bootstrap

Run commands from the repository root in `~/.homelab` or `~/.setup`.
Run full checks on a workstation. For the 4 GiB VPS use
[the bounded evaluation on Koi](deployment.md#test-a-local-change).

## Check and build

Enter the development shell if direnv hasn't already loaded it. Format
only the Nix files you changed.

```sh
nix develop
```

```sh
nixfmt <files...>
```

Evaluate the flake and run the checks for the current platform on a workstation.
The [profile checks](../nix/checks.nix) evaluate minimal hosts through the same
constructors as the real machines. On x86_64 Linux they exercise the desktop
and server profiles. On Apple Silicon they exercise the Darwin workstation.
The full check on x86_64 Linux also runs the Prometheus alert tests.

```sh
nix flake check --no-build
nix flake check
```

To evaluate the other platform's profile checks without a remote builder,
run the relevant command below.

```sh
nix eval --raw .#checks.aarch64-darwin.darwin-profile.drvPath
nix eval --raw .#checks.x86_64-linux.desktop-profile.drvPath
nix eval --raw .#checks.x86_64-linux.server-profile.drvPath
```

Build the target without activation. Replace `<host>` with the NixOS host name.

```sh
nix build .#nixosConfigurations.<host>.config.system.build.toplevel
```

For the Mac use

```sh
nix build .#darwinConfigurations.fellow-sci.system
```

For a manual switch or to test committed changes, follow
[deployment and recovery](deployment.md). Check the diff first. Flake
updates are independent of deployment. Use `nix flake update` for all inputs
or `nix flake update <input-name>` for a single input.

## Add a Linux host

Register the host in [nix/nixos.nix](../nix/nixos.nix), import the hardware
scan and a profile, and set hostname, state version, bootloader, storage
and login credentials in the host.

- [Desktop](../nixos/profiles/desktop.nix) includes Niri and Hyprland and their
  Home Manager settings. See [sci](../hosts/sci/default.nix) for optional
  features and [devices.nix](../hosts/sci/devices.nix) for display and radio settings.
- [Server](../nixos/profiles/server.nix) enables OpenSSH with the NixOS firewall
  default. Set keys, authentication, firewall rules, Tailscale enrollment,
  sudo policy, garbage collection and upgrades explicitly on each host.
  Select workloads there too. [Misaki](../hosts/misaki.nix) still uses the
  [legacy entry point](../nixos/configuration.nix).

## Secrets

Use [the SOPS rules](../.sops.yaml) to choose recipients by file. Keep
[Koi's keys](koi.md#sops-identity) separate from the shared `secrets.yaml`.
Rustic has [per-host credential files](backups.md). Never commit plaintext
secrets.

Hosts using the shared file derive their age identity from
`/etc/ssh/ssh_host_ed25519_key`. Add a new host's recipient to the shared
rule in `.sops.yaml`, then run

```sh
sops updatekeys secrets.yaml
```

## Cross-architecture builds

Building `misaki` (`aarch64-linux`) from `x86_64-linux` requires binfmt
emulation or a remote builder. [Scilo](../hosts/scilo/default.nix) already
enables `boot.binfmt.emulatedSystems = [ "aarch64-linux" ]`.

On non-NixOS Linux with qemu-user-static, one way to register AArch64 is

```sh
sudo update-binfmts --package qemu-user-static --remove qemu-aarch64 /usr/bin/qemu-aarch64-static
sudo update-binfmts \
    --package qemu-user-static \
    --install qemu-aarch64 /usr/bin/qemu-aarch64-static \
    --magic '\x7f\x45\x4c\x46\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\xb7\x00' \
    --mask '\xff\xff\xff\xff\xff\xff\xff\x00\xff\xff\xff\xff\xff\xff\xff\xff\xfe\xff\xff\xff' \
    --offset 0 \
    --credential yes \
    --fix-binary yes
```

## macOS bootstrap

Use Homebrew and Determinate Nix on `fellow-sci`. Keep Determinate as the
only Nix installation manager. Review the
[Comin setup and Full Disk Access requirements](deployment.md#comin-on-fellow-sci)
before the first activation. Use `~/.setup` for the local Comin checkout.

```sh
# Install Homebrew first if needed.
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Install Determinate Nix, then clone this repo.
git clone https://github.com/sciyoshi/homelab.git ~/.setup
cd ~/.setup

nix build .#darwinConfigurations.fellow-sci.system
sudo ./result/sw/bin/darwin-rebuild switch --flake .#fellow-sci
```

If `/run` is missing on a fresh macOS install, run

```sh
echo "run	private/var/run" | sudo tee -a /etc/synthetic.conf
/System/Library/Filesystems/apfs.fs/Contents/Resources/apfs.util -t
```
