# AGENTS.md

Personal Nix homelab config. This is a public repo, but it is for my machines
only. Prioritize making it easy for me and future agents to change safely, not
onboarding strangers.

[README.md](README.md) gives the overview and links to the [runbooks](docs/).
Keep operational procedures in `docs/` and implementation details in comments
beside the relevant configuration.

The repo is normally checked out at `~/.homelab`; newer machines may use
`~/.setup`. Hosts keep local checkouts so quick local `nixos-rebuild` or
`darwin-rebuild` testing stays possible even though the long-term goal is
centralized automation and daily deployment.

## Current Operating Model

- Most editing and automation happens from `fellow-sci` or `sci`.
- `fellow-sci` is the Mac laptop. Comin deploys Darwin locally;
  the previous Claude automation has been removed. Flake updates remain separate.
- `sci` is the home Linux desktop and has the better GPU for ML workloads.
- `scilo` is the home Linux server, usually accessed over SSH for persistent
  services or server-side work.
- `koi` is the OVH VPS, with Btrfs root rollback and Tailscale.
- `misaki` is a Raspberry Pi in Montreal used as a borg backup target.
- `homeConfigurations.sciyoshi` is intentional: it is the standalone Home
  Manager profile for Ubuntu/WSL2 VMs, not an orphaned host.

The desired direction is centralized automation/editing, daily deployment to
remote hosts, quick local test switches where useful, and easy rollback through
Nix generations and deploy tooling.

## Layout

```text
flake.nix                  # inputs + outputs dispatcher
docs/                      # operational guides and recovery procedures
nix/
  checks.nix               # isolated profiles and monitoring tests
  darwin.nix               # darwinConfigurations = { fellow-sci = ...; }
  nixos.nix                # nixosConfigurations
  home-manager.nix         # NixOS, Darwin and standalone Ubuntu/WSL2 integration
  shell.nix                # devShell
  sd-utils/                # custom sd-image module for misaki
hosts/
  fellow-sci/default.nix   # Mac: profile, optional modules and machine facts
  sci/                     # default.nix, hardware.nix, devices.nix, edid.bin, rollback.nix
  scilo/                   # default.nix, hardware.nix
  koi/                     # default.nix, hardware.nix, disko.nix, networking.nix, rollback.nix
  misaki.nix               # Raspberry Pi backup target
nixos/                     # shared NixOS modules and service configs
  profiles/                # base, desktop and server profiles
  desktop/                 # applications, audio, fonts, networking and session
  modules/                 # administration, OpenSSH, development DNS, gaming and Nvidia
  modules/rustic/          # scheduled backup jobs and shared BHS profile
  services/home-assistant/ # native HA on sci, separate from scilo's container
  services/pds-https.nix   # Caddy and DNS-01 certificates for the PDS
  services/tranquil-pds.nix # Tranquil, PostgreSQL and persistent PDS data
  services/vaultwarden.nix # Vaultwarden on scilo, database and attachment backups
darwin/                    # shared nix-darwin modules
  profiles/workstation.nix # defaults for any personal Mac
  modules/                 # Determinate, defaults, Homebrew, applications, fonts
                           # and login environment; optional development and Comin
home/                      # Home Manager modules shared across hosts/profiles
  darwin/                  # macOS user preferences
  linux/                   # desktop preferences, agents, gaming and local inference
  standalone.nix           # Ubuntu/WSL2 user and generic Linux settings
overlays/                  # custom package overlays
k3s/                       # Kubernetes-side config artifacts
secrets.yaml               # shared SOPS secrets, age + pgp
secrets/koi.yaml           # Koi-only SOPS secrets
secrets/koi-rustic.env     # SOPS-encrypted Rustic credentials for koi
secrets/sci-rustic.env     # SOPS-encrypted Rustic credentials for sci
secrets/scilo-rustic.env   # SOPS-encrypted Rustic credentials for scilo
.sops.yaml                 # recipients
```

Hosts and outputs:

| Name | Platform | Role |
| --- | --- | --- |
| `fellow-sci` | `aarch64-darwin` | Work laptop, nix-darwin + Home Manager + Homebrew |
| `sci` | `x86_64-linux` | Home desktop, niri/hyprland, Nvidia GPU, ML workloads |
| `scilo` | `x86_64-linux` | Home server, persistent services, backups, home automation, media |
| `koi` | `x86_64-linux` | OVH VPS, Btrfs blank-root restore, Tailscale |
| `misaki` | `aarch64-linux` | Montreal Raspberry Pi, borg backup target |
| `sciyoshi` | `x86_64-linux` | Standalone Home Manager output for Ubuntu/WSL2 VMs |

## Conventions

### Commits

Use Conventional Commits.

Types:

- `feat` — new host, new module, new service
- `fix` — bug fix, broken build, wrong config
- `chore` — flake lock bumps, housekeeping, no behavior change
- `refactor` — moving things without changing behavior
- `docs` — README, docs, AGENTS.md and module comments

Useful examples:

- `feat(scilo): enable jackett`
- `fix(immich): bump memory limit`
- `chore: flake update`
- `chore(flake): bump flox to 1.11.2`
- `feat(darwin): add obsidian cask`

Keep the subject <=72 chars, imperative mood, no trailing period. Add a body
when the why is not obvious from the diff.

### Nix Style

- Formatter is `nixfmt` from nixpkgs. Run it on any Nix file you touch.
- Prefer extending existing modules over creating new top-level files.
- Keep host files minimal. Select modules with imports and supply machine-specific
  values there. Put service configuration, secret declarations, firewall rules
  and persistent state in the corresponding module under `nixos/services/`.
- Shared NixOS bits go in `nixos/`. Shared Home Manager bits go in `home/`.
- The desktop profile imports the base profile and matching Home Manager
  preferences. Select optional features in the host. Keep monitor and radio
  settings in `hosts/sci/devices.nix` and the hardware scan separate.
- The server profile imports the base profile, administration tools and
  OpenSSH for `scilo` and `koi`. Keep authentication, firewall policy, Tailscale
  enrollment, garbage collection, upgrades and workload selection host-specific.
  `misaki` still uses the legacy `nixos/configuration.nix` entrypoint.
- The Darwin workstation profile holds what every personal Mac gets and its
  Home Manager imports. `darwin/modules/development.nix` and
  `darwin/modules/comin.nix` are optional; select them in the host. The host
  supplies the state version, user ID, `services.comin.hostname` and
  `homelab.development.colimaAddress`.
- nix-darwin merges list options by import depth, so moving a package between
  Darwin modules reorders `environment.systemPackages` and changes the system
  derivation. Verify such a change is order-only before accepting it.
- If a package needs an overlay, put it under `overlays/` and wire it into the
  host that needs it. Do not make overlays global by default.
- Do not remove `cache.flox.dev` from trusted substituters.
- On Darwin, `determinateNix.enable = true`; do not add a second Nix install
  manager.

### Secrets

SOPS recipients live in `.sops.yaml`. Koi uses its own creation rule for
`secrets/koi.yaml` and `secrets/koi-rustic.env`. Keep Koi out of the shared
`secrets.yaml` recipients.
Koi uses native PQ age recipients on Koi and sci. Its identity lives at
`/persist/var/lib/sops-nix/key.txt`. SSH key import is disabled on Koi.
Sci also disables SSH import and uses its own native PQ identity at the same
path. Only `sci_pq` and `sciyoshi` receive `secrets/sci-rustic.env`.
Scilo uses the same persistent path for its own PQ age identity. Only
`scilo_pq` and `sciyoshi` receive `secrets/scilo-rustic.env`. Keep the separate
SSH-derived `scilo` recipient and Ed25519 import for `secrets.yaml`.

Hosts using the shared file derive age keys from:

```text
/etc/ssh/ssh_host_ed25519_key
```

For new hosts that need shared secrets, add their age recipient to the
shared rule in `.sops.yaml`, then run:

```sh
sops updatekeys secrets.yaml
```

Never commit plaintext secrets. Never ask for the sops passphrase; let the user
run sops commands.

## Common Commands

Assume the dev shell is available through `nix develop` or direnv.

Format Nix files:

```sh
nixfmt <files...>
```

Evaluate the flake:

```sh
nix flake check --no-build
nix flake check
```

Update flake inputs:

```sh
nix flake update
nix flake update <input-name>
```

Build one NixOS host:

```sh
nix build .#nixosConfigurations.<host>.config.system.build.toplevel
```

Build Darwin:

```sh
nix build .#darwinConfigurations.fellow-sci.system
```

Switch local NixOS from the local checkout:

```sh
sudo nixos-rebuild switch --flake ~/.homelab#<host>
sudo nixos-rebuild switch --flake ~/.setup#<host>
```

Switch Darwin:

```sh
sudo darwin-rebuild switch --flake ~/.homelab#fellow-sci
```

Standalone Home Manager for Ubuntu/WSL2:

```sh
home-manager switch --flake ~/.homelab#sciyoshi
```

Check automated deployments with `comin status` on `koi`, `sci`, `scilo` or `fellow-sci`.
Other hosts still use manual rebuilds. See [the Comin workflow](docs/deployment.md).

## Before Finishing A Change

1. `nixfmt` any Nix files you edited.
2. Run `nix flake check --no-build` at minimum. Profile assertions run at
   evaluation time. Run `nix flake check` on x86_64 Linux for Prometheus tests.
3. For a host change, build that host's toplevel, or the Darwin equivalent.
4. Stage only the files you meant to touch. `flake.lock` often tags along; call
   it out if it does.
5. Commit with a conventional-commits message if the user asked for a commit.

For shared refactors, compare affected system and Home Manager derivation
paths to the previous revision with the same lock file. Investigate changes
with `nix store diff-closures` on built outputs and compare evaluated units,
mounts, firewall rules and activation scripts as applicable. Keep incomplete
work off Comin branches. Verify initrd changes with an approved reboot and
recovery test, keeping a known good generation available.

Do not deploy remote hosts or run `darwin-rebuild switch` / `nixos-rebuild
switch` without explicit user approval. Those are side-effectful and the user
wants to eyeball diffs first.

## Gotchas

- `misaki` is `aarch64-linux`. Cross-building from `x86_64-linux`
  needs binfmt or a remote builder.
- `scilo` has `boot.binfmt.emulatedSystems = [ "aarch64-linux" ]` so it can
  cross-build for Raspberry Pi hosts.
- `hosts/koi/disko.nix` defines the main disk and Btrfs `root`, `home`, `nix`,
  and `persist` subvolumes. `hardware.nix` uses that disk for GRUB.
  `networking.nix` owns OVH routing and the Tailscale firewall rules.
  Keep the initrd guard and recovery specialisation together in `rollback.nix`.
  The initrd restores `root` from read-only `blank`; service state must be in
  `environment.persistence`. The `no-rollback` specialisation is for recovery.
  Its first boot requires the SSH host keys staged under `/persist/etc/ssh`.
  Connect over Tailscale with `ssh sciyoshi@koi` and use passwordless sudo.
  For a fresh install, follow [Koi enrollment](docs/koi.md#fresh-installation) before closing WAN SSH.
- Comin runs on koi, sci, scilo and fellow-sci, using default `main` and
  `testing-<hostname>` branches on GitHub (300s) and the host's `~/.setup` (5s).
  Eligible local testing commits take precedence over GitHub testing commits and
  must descend from the latest `main` commit. NixOS tests leave the boot default
  unchanged; Darwin tests run full activation. `/var/lib/comin` is persisted on
  koi, sci and scilo. All three import `nixos/services/comin.nix` and set their own
  `services.comin.machineId`. Comin never updates the editable working tree or flake inputs.
  Suspend Comin before manual deployments. Follow [the local workflow](docs/deployment.md#manual-switches).
  Run full-repository checks on the workstation: koi has only 4 GiB RAM.
  Bound on-host evaluations with a systemd memory limit, as shown in
  [the Koi example](docs/deployment.md#test-a-local-change).
  Pinned Comin can skip returning from a local test to an already-deployed
  system path. Reset the testing ref to upstream, restart Comin, and verify
  activation as described in [recovery](docs/deployment.md#return-to-main).
  This issue remains unpatched.
  fellow-sci uses the upstream Darwin module, an admin-group control socket, and
  `/var/log/comin.log`. Automatic switching and Comin's self-restart were verified
  on 2026-11-17. Comin is resumed. launchd runs Comin under
  `/usr/local/libexec/comin-launcher`, which holds macOS Full Disk Access so
  the grant survives Comin store path changes. Activation replaces the launcher
  only when `overlays/comin-launcher.c` changes; regrant access after that.
  Its daemon PATH overrides upstream's disabled `nix.package` reference to use
  Determinate's `/nix/var/nix/profiles/default/bin` plus macOS utility directories.
  GUI session variables are set only by the existing login agent:
  `launchd.user.envVariables` attempts `launchctl setenv` in the system session
  during background activation, which SIP blocks.
  Comin 0.14.0 skips `activate-user` when it is absent in the target build.
  A daemon that still requires the script needs a manual switch to upgrade.
  The missing `/run/booted-system` log
  also occurs during successful Darwin switches.
- `k3s/traefik-config.yaml` is a Kubernetes-side artifact outside the Nix module
  graph.
- This repo has local uncommitted work sometimes. Never revert user changes you
  did not make.
