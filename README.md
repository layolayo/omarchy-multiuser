# omarchy-multiuser

Opt-in, cleanly reversible multi-user modules for [Omarchy](https://omarchy.org).

Omarchy ships with a streamlined single-user appliance model, while retaining the full Arch Linux multi-user foundation underneath (`useradd`, `passwd`, PAM, `loginctl`, `greetd`, `/etc/skel`, and per-user `omarchy-provision-user`). This project provides modular drop-ins—plus **roll-in**, **roll-out**, and **verification** tools—so multi-user login, user lifecycle management, bar switching, and privilege boundaries can be enabled, tested, and cleanly rolled back to stock Omarchy at any time without modifying a single file under `/usr/share/omarchy`.

---

## How It Operates

### Boot & Login Flow
1. **LUKS disk unlock (if encrypted):** On an encrypted Omarchy install, the first password prompt at boot is Plymouth unlocking the disk, unchanged from stock Omarchy.
2. **Multi-user greeter (`greetd` + Hyprland + Quickshell):** Once the disk is unlocked (or on logout), `greetd` launches `/usr/share/omarchy-multiuser/greeter/greeter`, which enumerates eligible local human accounts (`UID 1000–59999` with a valid login shell) and renders a keyboard/mouse user picker reusing Omarchy's native splash theme and assets.
   - `Up`/`Down`, `Left`/`Right` (when the password field is empty), or clicking `‹` / `›` switches the selected account.
   - `Tab` toggles password visibility; `Shift+Tab` switches keyboard layout.
3. **User pre-selection (`next-user` & `last-user`):**
   - If a user clicked another account in the **Switch User** bar widget, `/var/lib/omarchy-multiuser/next-user` pre-selects that account once and is immediately cleared.
   - Otherwise, `/var/lib/omarchy-multiuser/last-user` highlights the last account that successfully signed in.
   - Authentication always goes through PAM (`omarchy-login`) via `greetd`—passwords are never bypassed.
4. **Desktop session & `OMARCHY_PATH` safety:**
   - Every user launches Omarchy's stock `/usr/share/omarchy/default/splash/login-session` (`uwsm start ... hyprland.desktop`).
   - If the host uses `omarchy dev link` (`/etc/omarchy.conf` pointing `OMARCHY_PATH` inside an admin's `0700` home directory), the `/etc/xdg/uwsm/env.d/90-omarchy-multiuser` and `/etc/profile.d/99-omarchy-multiuser.sh` drop-ins automatically fall back to `/usr/share/omarchy` for any user who cannot read the linked checkout.

### Security & Isolation Model
- **Home isolation (`0700`):** `omarchy-user add` enforces `0700` permissions on new home directories, and `omarchy-multiuser-verify --installed` audits all human accounts for `0700` isolation.
- **Seat-scoped hardware access:** Standard users are **not** added to `wheel`, `input`, `video`, or `audio` (avoiding permanent `/dev/input/event*` keylogging exposure); `systemd-logind` dynamically grants `uaccess` ACLs strictly to the active foreground session.
- **Polkit boundary:** `/etc/polkit-1/rules.d/50-omarchy-multiuser.rules` allows active local standard users to manage Wi-Fi/NetworkManager, power profiles, and single-session suspend, while keeping multi-session suspend, system updates, and package management restricted to `wheel`.
- **Update UX guard:** `/usr/local/bin/omarchy-update` passes admins (`root`/`wheel`) straight through to stock `omarchy-update` and gives standard users a clear message instead of mid-update `sudo` failures. *(Note: this is a UX guard via `PATH`; actual privilege enforcement comes from `sudo`/`wheel` and Polkit.)*
- **Unprivileged home writes:** `omarchy-user sync-plugin` performs all file writes and `shell.json` edits inside user home directories via `runuser -u <user>`, never as `root`.

---

## Architecture

Nothing in `/usr/share/omarchy` is edited. All additions live in their own paths or standard Linux drop-in directories:

| Component | Target Path | Purpose |
|---|---|---|
| Multi-user greeter | `/usr/share/omarchy-multiuser/greeter/` | `greetd` launcher, Hyprland config, and Quickshell user-picker UI with `next-user` / `last-user` selection |
| User handler CLI | `/usr/local/bin/omarchy-user` | Create, provision headlessly, list, manage roles (`admin` / `standard`), sync bar plugin, and safely remove accounts |
| Non-admin update guard | `/usr/local/bin/omarchy-update` | Passes admins (`wheel`) through to stock `omarchy-update`; blocks standard users cleanly |
| Switch User bar plugin | `/etc/skel/.config/omarchy/plugins/layolayo.multiuser/` | Omarchy shell bar widget + popup showing active user, role, clickable per-user switch targets, and Lock Screen |
| First-login fallback hook | `/etc/systemd/user/omarchy-multiuser-provision.service` | Runs `omarchy-provision-user --first-install` headlessly before Hyprland for any manually created accounts |
| `OMARCHY_PATH` fallback | `/etc/xdg/uwsm/env.d/90-omarchy-multiuser`, `/etc/profile.d/99-omarchy-multiuser.sh` | Falls back to `/usr/share/omarchy` when another user's `omarchy dev link` path is unreadable |
| Polkit rules | `/etc/polkit-1/rules.d/50-omarchy-multiuser.rules` | Allows active local standard users everyday hardware controls while keeping admin actions gated to `wheel` |
| State & stock backup | `/var/lib/omarchy-multiuser/` | Stores checksummed original `/etc/greetd/config.toml` backup, `last-user`, `next-user`, and install marker |
| Arch packaging | `packaging/PKGBUILD`, `packaging/omarchy-multiuser.install` | Build/install cleanly via `makepkg -si` with automatic `rollout` on `pacman -R` |
| Roll-in / Roll-out / Verify | `bin/omarchy-multiuser-rollin`, `bin/omarchy-multiuser-rollout`, `bin/omarchy-multiuser-verify` | Idempotent enablement, checksummed backup, verification, and byte-for-byte restoration to stock Omarchy |

---

## Installation

### Option A — From Git (recommended for testing and development)

```bash
git clone https://github.com/layolayo/omarchy-multiuser.git
cd omarchy-multiuser

# 1. Optional: run isolated Tier 1 tests (zero host impact)
./tests/run-tier1.sh

# 2. Optional: preview the greeter UI inside your current desktop (Esc exits)
./tests/preview-greeter.sh

# 3. Dry-run on the live host
sudo ./bin/omarchy-multiuser-rollin --dry-run

# 4. Roll in (backs up stock /etc/greetd/config.toml, takes a Snapper snapshot if available,
#    and syncs the Switch User bar widget to all existing users)
sudo ./bin/omarchy-multiuser-rollin --snapshot

# 5. Verify installation and 0700 home isolation
omarchy-multiuser-verify --installed
```

### Option B — As an Arch Package (`PKGBUILD`)

```bash
git clone https://github.com/layolayo/omarchy-multiuser.git
cd omarchy-multiuser/packaging
makepkg -si

# Enable multi-user login (also syncs the Switch User widget to existing users) and verify
sudo omarchy-multiuser-rollin --snapshot
omarchy-multiuser-verify --installed
```

### Activating the Greeter
`greetd` reads `/etc/greetd/config.toml` only when `greetd.service` starts. After running `omarchy-multiuser-rollin`, **reboot** (recommended), or switch to a TTY (`Ctrl+Alt+F3`) and run:

```bash
sudo systemctl restart greetd
```
*(Restarting `greetd` immediately ends the current graphical session and opens the new greeter on VT1.)*

---

## Day-to-Day User Administration

```bash
# List human accounts, roles (admin/standard), home permissions, and provisioning state
omarchy-user list

# Create a standard desktop user (0700 home, headless Omarchy provisioning, Switch User widget pinned)
sudo omarchy-user add alice --standard

# Create an administrator (wheel group)
sudo omarchy-user add bob --admin

# Promote or demote a user (refuses to demote the last remaining admin)
sudo omarchy-user role alice admin
sudo omarchy-user role alice standard

# Install and pin the Switch User bar plugin for an existing user (or --all)
sudo omarchy-user sync-plugin alice
sudo omarchy-user sync-plugin --all

# Remove a user (refuses to remove the active user, a logged-in user, or the last admin)
sudo omarchy-user remove alice                 # preserves /home/alice
sudo omarchy-user remove alice --delete-home   # also removes /home/alice
```

---

## Removal & Rollback to Stock Omarchy

Rolling back restores your original `/etc/greetd/config.toml` **byte-for-byte** (verified against its SHA-256 backup), unpins and removes the Switch User bar plugin and shell env guard from existing users, and removes all installed drop-ins, binaries, Polkit rules, systemd units, and `/etc/skel` additions. User home directories and personal files are **never** deleted automatically.

```bash
# 1. Optional: remove any secondary accounts you no longer want
sudo omarchy-user remove alice --delete-home

# 2. Roll back to stock Omarchy
sudo omarchy-multiuser-rollout

# 3. Verify stock state (zero leftover drop-ins, stock greetd config restored)
omarchy-multiuser-verify --stock
```

If installed via `PKGBUILD`, removing the package (`sudo pacman -R omarchy-multiuser-git`) triggers `omarchy-multiuser-rollout` automatically via its `pre_remove` hook.

Finally, **reboot** (or run `sudo systemctl restart greetd` from `Ctrl+Alt+F3`) so `greetd` reloads the restored stock configuration.

### Emergency TTY Recovery
If a greeter issue ever prevents graphical login, switch to `Ctrl+Alt+F3`, sign in as an admin, and run:

```bash
sudo /usr/local/bin/omarchy-multiuser-rollout
sudo systemctl restart greetd
```

If `omarchy-multiuser-rollout` is unavailable, Omarchy's built-in tool restores stock login directly:

```bash
sudo omarchy-system-login <your-username> --autologin
sudo systemctl restart greetd
```

---

## Testing

See [docs/TEST_PROCEDURE.md](docs/TEST_PROCEDURE.md) for the full 3-tier verification guide (Tier 1 isolated `--root` suite, Tier 2 windowed greeter preview, and Tier 3 live roll-in/roll-out checklist).

---

## Known Limitations & Potential Solutions

1. **Sequential user switching (no concurrent graphical desktops):**
   - `greetd` intentionally manages a single graphical VT (VT1). Clicking **Switch User** cleanly ends the current Hyprland session (`uwsm stop`) and opens the greeter with the chosen user pre-selected.
   - **Potential solution (trade-off):** Keeping multiple live Wayland desktops open simultaneously on separate VTs requires replacing `greetd` with a multi-VT display manager (such as SDDM or GDM) and managing GPU/PipeWire/Bluetooth session handoff across VTs. That diverges significantly from Omarchy's native boot splash and `greetd` pipeline, so sequential switching is preferred here for reliability and clean rollback.

2. **Shared LUKS boot passphrase on encrypted installs:**
   - Whole-disk LUKS encryption unlocks the root volume before the greeter starts.
   - **Potential solutions (standard Linux tools, no changes to `omarchy-multiuser` required):**
     - **Per-user LUKS2 key slots:** LUKS2 supports up to 32 independent passphrases on the same encrypted volume, so each user can boot the machine with their own passphrase without sharing yours:
       ```bash
       # Find your LUKS partition (e.g. /dev/nvme0n1p2), then add a key slot:
       sudo cryptsetup luksAddKey /dev/<luks-partition>
       ```
     - **TPM2 auto-unlock:** Enrol the machine's TPM2 chip so the disk unlocks automatically at boot and lands straight on the multi-user greeter, where each user authenticates with their own Linux password:
       ```bash
       sudo systemd-cryptenroll --tpm2-device=auto /dev/<luks-partition>
       ```
       *(Keep your recovery passphrase in a key slot as a fallback in case firmware/PCR values change.)*
   - Home isolation between accounts relies on Unix `0700` permissions (meaning `root` / `wheel` admins can still inspect other homes). Per-user home encryption (`systemd-homed` / `fscrypt`) is not currently integrated because Omarchy assumes standard `/etc/passwd` + `/home/<user>` layouts.

3. **Non-admin `omarchy-update` guard is a UX convenience:**
   - `/usr/local/bin/omarchy-update` intercepts `PATH` lookups to give standard users a clear message; real enforcement is handled by `sudo`/`wheel` and Polkit.

4. **Upstream Omarchy splash QML dependency:**
   - The multi-user greeter reuses `/usr/share/omarchy/default/splash/ui/` components directly so it always matches Omarchy's theme. After major Omarchy updates, run `./tests/preview-greeter.sh` to verify compatibility before logging out.

## Licence

MIT
