# Homelab reorganization

**`fellow-sci`, `scilo`, `sci`, and `koi` must keep working throughout the
migration.** Every intermediate commit must leave all four systems usable,
rebuildable under their existing flake names, and recoverable. Comin can
activate commits on `koi` and `fellow-sci` automatically. Keep incomplete
work off deployment branches, including local testing branches.

The goal is to add a Linux desktop by supplying its hardware, identity and a
short list of imports. A new Mac should inherit the same Darwin workstation
defaults as `fellow-sci`. Servers should share an administration environment
and select their workloads independently.

`misaki` will likely be retired or replaced. Keep its current configuration
available while it serves as a Borg target. Defer a dedicated Pi migration
and avoid designing the server profile around its legacy dependencies.

## Target layout

Use ordinary Nix module imports. Keep the existing flake outputs, dev shell,
overlays, encrypted secrets and standalone Ubuntu/WSL2 Home Manager profile.
The tree shows the intended boundaries. Split files as their contents move.

```text
flake.nix
nix/
  nixos.nix                    # NixOS constructor and host list
  darwin.nix                   # Darwin constructor and host list
  home-manager.nix             # NixOS, Darwin and standalone Home Manager wiring
  shell.nix
  sd-utils/                    # Existing Pi image support

hosts/
  sci/                         # default.nix, hardware.nix, devices.nix, edid.bin
  fellow-sci/                  # default.nix
  scilo/                       # default.nix, hardware.nix, storage.nix
  koi/                         # default.nix, hardware.nix, disko.nix, networking.nix
  misaki.nix                   # Keep the current entrypoint for now

nixos/
  profiles/                    # base.nix, desktop.nix, server.nix
  modules/                     # Users, SSH, Tailscale, Nix, secrets, Comin,
                               # persistence, rollback, Nvidia, gaming, Podman
  desktop/                     # Session, audio, networking, fonts, applications
  services/                    # Borg, databases, Immich, media, nginx, etc.
    home-assistant/            # Native HA, automations, Matter, Eufy, Funnel

darwin/
  profiles/workstation.nix
  modules/                     # Determinate, defaults, Homebrew, apps, fonts,
                               # development, login environment, Comin

home/
  default.nix                  # Common personal environment
  common.nix  shell.nix  git.nix  starship.nix
  development.nix  ai-tools.nix
  linux/                       # Desktop, Waybar, Wofi, browsers, gaming, local LLM
  darwin/                      # macOS user preferences
  standalone.nix               # Current home/linux.nix for Ubuntu/WSL2

shared/                        # Common cache data, fonts, Comin remotes
overlays/  scripts/  k3s/
```

## Composition rules

- **Constructors** wire flake inputs, architecture and Home Manager once per
  platform. Let `mkHost` take the system, host module and extra modules such
  as disko. Preserve the Pi image module's `nixpkgs` argument and the current
  platform differences in Home Manager integration.
- **Hosts** select imports and supply machine facts such as hostname, state
  version, disks, interfaces, device paths, user IDs and recovery requirements.
  Keep generated hardware definitions separate from hand-written settings.
- **Profiles** collect defaults that should follow a machine's role. Use
  `lib.mkDefault` for settings that hosts are expected to override.
- **Modules** own independently selectable features. Use explicit imports
  for selection and typed options for varying values or coordination. Avoid
  hostname checks and wrappers around existing NixOS options.
- **Services** own their packages, overlays, users, secret declarations,
  firewall requirements, backup sources and persistent state. Apply persistence
  only on machines using it. Keep provider-specific access policy at the host.
- **Shared data** can feed both platforms where the values coincide. Preserve
  platform-specific cache keys, trusted users and the Flox substituter. Keep
  systemd and launchd implementation details in their respective modules.

### Profiles

| Profile | What it includes |
| --- | --- |
| NixOS base | Nix settings and caches, basic utilities, account identity, shell and locale defaults |
| NixOS desktop | Base, NetworkManager, Bluetooth, PipeWire, printing, greetd, Niri, Hyprland, polkit, fonts, desktop applications and matching Home Manager imports |
| NixOS server | Base, OpenSSH and administration tools. Preserve per-host authentication, firewall, Tailscale enrollment, garbage collection and upgrade policies |
| Darwin workstation | Determinate Nix, Home Manager, Finder and Dock preferences, keyboard defaults, Touch ID, fonts, Homebrew, common apps and GUI login environment |

Keep deployment, containers, exit-node routing, GPUs, gaming, rollback and
individual services opt-in. A new Linux desktop should be usable without an
Nvidia GPU, `/srv/data`, home automation radios or a particular monitor.

### Example host

This sketch of `hosts/sci/default.nix` shows the intended split. Keep the
hardware scan in `hardware.nix` and device-specific settings such as the
monitor EDID and radio paths in `devices.nix`.

```nix
{
  imports = [
    ./hardware.nix
    ./devices.nix
    ../../nixos/profiles/desktop.nix
    ../../nixos/modules/btrfs-rollback.nix
    ../../nixos/modules/nvidia.nix
    ../../nixos/modules/gaming.nix
    ../../nixos/modules/development.nix
    ../../nixos/services/home-assistant
  ];

  networking.hostName = "sci";
  system.stateVersion = "25.05";

  home-manager.users.sciyoshi.imports = [
    ../../home/linux/local-llm.nix
  ];
}
```

### Home Manager

Keep shell, Git, Starship, SSH, GPG and XDG conventions in the common user
environment. Extract development tools and coding agents from `home/common.nix`.
Initially import both everywhere they are present today. Review server package
reductions separately. Keep the full development environment available on
`sci`, `fellow-sci` and the standalone profile.

Split `home/sci.nix` into reusable desktop preferences, gaming and local ML.
Keep the Firefox profile paired with the system Firefox package. Keep CUDA,
Glimmer, Pi's local provider and the model directory together. Supply the
wallpaper directory and model storage path from the host.

## Host-specific work and checks

### sci

- Move the native Home Assistant stack out of `hosts/sci/default.nix`.
  Group automations, Google credentials, Thread/Matter, Eufy/go2rtc and the
  separate Tailscale Funnel under `nixos/services/home-assistant/`.
- Preserve the radio paths, interface-specific firewall rules, state ownership
  and the independent `ha-sci` identity. Switching desktop Tailscale accounts
  must leave the HA endpoint available.
- Check graphical login, Waybar, audio, Nvidia, local inference, split DNS,
  HA integrations and persistent state. Keep the EDID beside its hardware
  definition.

### fellow-sci

- Split `hosts/fellow-sci/default.nix` into the workstation profile, development
  tools and DNS, and Darwin Comin. Keep Colima-specific addresses configurable.
- Preserve Determinate as the Nix installation manager, the Comin
  daemon PATH, admin socket, login agent and stable Full Disk Access launcher.
  Avoid changing the launcher source during file moves.
- Check GUI session variables, Homebrew apps, development DNS and Comin
  activation and restart. Darwin testing performs a full activation.

### scilo

- Keep disk UUIDs, media mounts, legacy Nvidia driver, container GPU support
  and ARM emulation explicit under `hosts/scilo/`.
- Extract Podman, databases, Immich, nginx/ACME, Vaultwarden, Samba, Jellyfin,
  Transmission, Frigate, Zigbee2MQTT and rumqttd. Preserve the existing
  containerized Home Assistant separately from the native deployment on `sci`.
- Separate Borg client defaults from repository hosting. Keep job schedules,
  sources, exclusions and destinations intact. Verify the Vaultwarden job's
  reference to retired `alpha` separately before changing its destination.
- Check mounts, file ownership, database access, container networking,
  proxies, media access and backup jobs. Keep the current UUID-based rollback
  script until a separate boot and recovery review.

### koi

- Separate disko, BIOS/UEFI boot support and OVH networking from the server
  profile. Preserve Tailscale-only SSH, locked passwords, passwordless sudo,
  IPv6 routing and the absence of required SOPS secrets.
- Keep Comin's machine ID, build workaround, mount dependencies, persisted
  state and memory limits. Run repository-wide checks on a workstation.
- Verify a fresh Tailscale SSH connection, closed WAN SSH, sudo, Comin status
  and recovery boot configuration before considering the migration complete.

### misaki and retired hosts

`hosts/misaki.nix` still imports `nixos/configuration.nix`, including OVH
guest hardware, k3s, Docker, NAT, exit-node routing and firewall settings.
Keep the old import path working while `misaki` uses it. Keep these settings
out of the new server profile.

If a replacement is needed, start with the server profile, its own hardware
and a Borg repository module. Confirm backup clients, access and a sample
restore before retiring the existing target.

The configurations for `alpha`, `beta`, `gamma` and `scipi4` are in Git history.
Their SOPS recipients remain in `.sops.yaml`. Review those separately with
the owner before changing recipients and re-encrypting `secrets.yaml`.

## Migration order

Each step should be independently reviewable and safe to deploy. Keep flake
updates, package removals, service moves between machines and policy changes
in separate work.

1. **Host layout.** Use `hosts/<name>/default.nix` for the four active systems,
   update imports, scripts and docs, and drop the four retired flake outputs.
   Compare against the pre-move baseline at `ea76a85`.
2. Consolidate constructors and Home Manager wiring. Preserve output names,
   architectures, state versions and existing package selections.
3. Extract the Linux desktop and Home Manager profiles. Separate gaming,
   Nvidia, development DNS, local ML and native Home Assistant.
4. Extract the Darwin workstation and its optional development and Comin modules.
5. Build the server profile from settings the servers already share. Move
   `scilo` services individually and separate `koi` provider configuration.
6. Share cache data, fonts and Comin remote settings where identical. Keep
   the local checkout first at 5 seconds and GitHub second at 300 seconds.
7. Consolidate persistence and then the matching `sci` and `koi` rollback
   implementations. Require the persisted login hash on `sci` and the ED25519
   host key on `koi` before deleting root. Preserve read-only snapshot checks
   and the `no-rollback` recovery specialisation on both.

## Verification for every step

1. Compare against the previous working revision with the same flake lock.
   Format touched Nix files with `nixfmt` and include new imports in Git
   before evaluating. Run the flake check on a workstation and build affected
   outputs on compatible builders. Shared changes require checking all four.

   ```sh
   nix flake check --no-build
   nix build --no-link --print-out-paths .#nixosConfigurations.sci.config.system.build.toplevel
   nix build --no-link --print-out-paths .#nixosConfigurations.scilo.config.system.build.toplevel
   nix build --no-link --print-out-paths .#nixosConfigurations.koi.config.system.build.toplevel
   nix build --no-link --print-out-paths .#darwinConfigurations.fellow-sci.system
   nix build --no-link --print-out-paths .#homeConfigurations.sciyoshi.activationPackage
   ```

2. Compare old and new store paths. Investigate differences with
   `nix store diff-closures` and compare evaluated services, firewall rules,
   users, mounts, persistence, boot settings and activation scripts. Resolve
   unexplained changes before proceeding.
3. Get explicit approval before activation or deployment. Follow the
   [deployment runbook](README.md#deployment-and-automation), retain a known
   good generation and verify one host at a time. Suspend Comin before manual
   deployment. A NixOS test leaves the boot default unchanged. An approved
   reboot and recovery check is needed to verify initrd changes.
4. If a check fails, stop the rollout and restore the known working revision
   or generation. Follow the README's Comin recovery steps and verify the
   active system. Moving a testing ref alone can leave the test system active.
