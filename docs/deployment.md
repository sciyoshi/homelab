# Deployment and recovery

[Build and review the change](builds.md) before activating it. Keep a known
good generation available. [Comin](https://github.com/nlewo/comin) activates
commits as root. Keep each local checkout trusted.

| Host | Testing branch | Local checkout |
| --- | --- | --- |
| `koi` | `testing-koi` | `~/.setup` is separate from the installation checkout in `~/.homelab` |
| `sci` | `testing-sci` | `~/.setup` links to `~/.homelab`. Recreate the link after a fresh checkout. |
| `scilo` | `testing-scilo` | `~/.setup` |
| `fellow-sci` | `testing-fellow-sci` | `~/.setup` |

## What activates

Push regular deployments to GitHub's `main`. A successful NixOS switch
also updates the boot default. To test a change on one machine, base its
testing branch on the latest `main`. Comin uses this order of precedence.

1. Eligible local testing commits in `~/.setup`, polled every five seconds.
2. Eligible testing commits on GitHub, polled every five minutes.
3. `main` when neither testing branch qualifies.

Comin keeps its own checkout in `/var/lib/comin`. Switching branches in
your working tree leaves existing testing refs in effect. Uncommitted edits
stay local. If `~/.setup` is absent, the local fetch fails and Comin continues
with GitHub. It never creates or updates the editable checkout or flake inputs.

**NixOS tests leave the boot default unchanged. Darwin tests run a full
activation**, including Home Manager, Homebrew and macOS preferences.
Darwin has no NixOS boot-menu fallback.

On a replacement Linux host, match `services.comin.machineId` to
`/etc/machine-id` before enabling the [NixOS module](../nixos/services/comin.nix).
Check `comin status` and the journal on the target. For example, from a
workstation run

```sh
ssh sciyoshi@scilo 'comin status'
ssh sciyoshi@scilo 'sudo journalctl -b -u comin -n 40 --no-pager'
```

## Test a local change

Create the testing branch from `origin/main` for the first test. For later
tests, rebase when upstream advances. Keep local `main` clean. To test
from another machine, push the testing branch to GitHub and check for an
eligible local override.

On `koi`, use the following workflow. Run full flake checks on a workstation.
Koi has only 4 GiB of RAM, so bound even a single host evaluation as shown.
Comin's memory limits do not cover separate `nix-daemon` builders.

```sh
cd ~/.setup
git fetch origin
git switch testing-koi
git rebase origin/main
# Edit hosts/koi/default.nix, format, and validate before committing.
nixfmt hosts/koi/default.nix
sudo systemd-run --scope -p MemoryMax=2G -p MemorySwapMax=256M \
  nix eval --raw .#nixosConfigurations.koi.config.system.build.toplevel.drvPath
git add hosts/koi/default.nix
# This commit triggers a local test without a push.
git commit -m 'feat(koi): describe the local change'
comin status
journalctl -u comin -f
```

## Return to main

Start with a clean working tree. Substitute the target hostname for
`koi` and use a fresh backup branch name each time.

```sh
cd ~/.setup
git fetch origin
git branch saved-koi-experiment testing-koi
git switch main
git merge --ff-only origin/main
git branch -f testing-koi origin/main
```

Reset the testing ref to the upstream baseline. Deleting it can leave
Comin's fetched ref intact. If GitHub's testing branch contains additional
eligible commits, it takes over. Preserve any wanted work there and reset
that branch to `main` too before expecting a return to `main`.

**Restart Comin and verify the active system.** Pinned Comin 0.14.0 can
skip an earlier system path as "already deployed" and leave the test
active. Restarting forces a comparison with the current deployment.
This issue remains unpatched. The original test is saved on
`comin-smoke-test-2026-11-17` in Koi's checkout.

On Linux run

```sh
sudo systemctl restart comin
```

On macOS run

```sh
sudo launchctl kickstart -k system/com.github.nlewo.comin
```

If restarted while suspended, the deployer can stay paused even when the
manager reports otherwise. When ready to resume, run `comin suspend`
followed by `comin resume`. Request a fetch and compare the active system
path with the intended build once activation finishes.

```sh
comin fetch
comin status
readlink /run/current-system
```

## Manual switches

Check `comin status` first. Suspend Comin on managed hosts to avoid
concurrent activations. For example, on `sci` run

```sh
comin status
comin suspend
sudo nixos-rebuild switch --flake ~/.homelab#sci
comin resume
```

Choose the command matching the target and checkout. Replace `<host>`
before running. On managed hosts resume only when ready to return control
to Comin, preserving any prior suspension. Misaki and standalone Home
Manager use manual rebuilds.

```sh
sudo nixos-rebuild switch --flake ~/.homelab#<host>
sudo nixos-rebuild switch --flake ~/.setup#<host>
sudo darwin-rebuild switch --flake ~/.homelab#fellow-sci
home-manager switch --flake ~/.homelab#sciyoshi
```

## Comin on fellow-sci

For a [fresh Mac](builds.md#macos-bootstrap), make sure `main` or the
eligible testing branch contains the [daemon configuration](../darwin/modules/comin.nix)
before starting it. Review the diff and build first. Administrators can use
the control socket. Keep the former Claude automation disabled.

```sh
cd ~/.setup
nix flake check --no-build
nix build .#darwinConfigurations.fellow-sci.system
# Run only after approving the activation.
sudo darwin-rebuild switch --flake .#fellow-sci
comin status
tail -f /var/log/comin.log
```

Grant **Full Disk Access** to the launcher in System Settings → Privacy &
Security → Full Disk Access. Click `+`, use Command-Shift-G to select
`/usr/local/libexec/comin-launcher`, and enable it. A grant to your terminal
does not cover launchd. A missing grant can cause App Management checks
for `/Applications/Nix Apps` to fail with a `kTCCServiceSystemPolicyAllFiles`
denial.

Regrant access after [the launcher source](../overlays/comin-launcher.c)
changes. Activation prints a reminder when it replaces the launcher.
Apply daemon changes with a manual switch, then [restart and verify
Comin](#return-to-main) after granting permission.

Comin 0.14.0 skips `activate-user` when the target build omits it. An older
daemon that requires it needs one manual switch to upgrade. The missing
`/run/booted-system` message also appeared during a successful automatic
switch on 2026-11-17 (`3c83de4`). Check the active path, Homebrew and Home
Manager activation, and resumed polling in the log.
