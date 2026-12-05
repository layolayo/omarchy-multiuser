# omarchy-multiuser

Opt-in, cleanly reversible multi-user modules for [Omarchy](https://omarchy.org).

Omarchy ships with a streamlined single-user appliance model, while retaining the full Arch Linux multi-user foundation underneath (`useradd`, `passwd`, PAM, `loginctl`, `greetd`, `/etc/skel`, and per-user `omarchy-provision-user`). This project provides modular drop-ins—plus **roll-in** and **roll-out** tools—so multi-user login, provisioning, and privilege boundaries can be enabled, tested, and cleanly rolled back to stock Omarchy at any time without modifying files under `/usr/share/omarchy`.

## Architecture

Nothing in `/usr/share/omarchy` is edited. All additions live in their own paths or standard Linux drop-in directories:

| Component | Target Path | Purpose |
|---|---|---|
| Multi-user greeter | `/usr/share/omarchy-multiuser/greeter/` | `greetd` launcher, Hyprland config, and Quickshell user-picker UI reusing Omarchy's splash assets |
| User handler CLI | `/usr/local/bin/omarchy-user` | Create, list, configure roles (`admin` / `standard`), and safely remove local accounts |
| First-login hook | `/etc/systemd/user/omarchy-multiuser-provision.service` | Runs `omarchy-provision-user` once on a new user's first login |
| Polkit rules | `/etc/polkit-1/rules.d/50-omarchy-multiuser.rules` | Lets standard desktop users manage everyday hardware (network, power) while keeping system administration gated to `wheel` |
| Roll-in / Roll-out | `bin/omarchy-multiuser-rollin`, `bin/omarchy-multiuser-rollout`, `bin/omarchy-multiuser-verify` | Idempotent enablement, full backup of stock `/etc/greetd/config.toml`, verification, and clean restoration to stock Omarchy |

## Quick Start

### 1. Run the isolated Tier 1 test suite (zero host impact)

```bash
./tests/run-tier1.sh
```

This tests `rollin`, `rollout`, `verify`, `omarchy-user`, and greeter user enumeration inside a disposable `--root` tree without touching the live system.

### 2. Preview the greeter UI inside your current desktop (Tier 2)

```bash
./tests/preview-greeter.sh
```

Launches the multi-user greeter in preview mode with mock accounts (`Escape` closes the preview cleanly without invoking `greetd`).

### 3. Live host roll-in and roll-out (Tier 3)

See [docs/TEST_PROCEDURE.md](docs/TEST_PROCEDURE.md) for the full pre-flight checklist, TTY fallback instructions, live verification steps, and rollback verification.

```bash
# Dry run first
sudo ./bin/omarchy-multiuser-rollin --dry-run

# Roll in (backs up stock /etc/greetd/config.toml first)
sudo ./bin/omarchy-multiuser-rollin

# Verify multi-user state
./bin/omarchy-multiuser-verify --installed

# Roll back to stock Omarchy
sudo ./bin/omarchy-multiuser-rollout

# Verify stock Omarchy restoration
./bin/omarchy-multiuser-verify --stock
```

## Licence

MIT
