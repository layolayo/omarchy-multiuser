# Test & Rollback Procedure

This procedure validates `omarchy-multiuser` in three tiers, progressing from zero-impact isolated checks to a full live roll-in and roll-out cycle.

---

## Tier 1 — Isolated Automated Tests (Zero Host Impact)

Run from the repository root:

```bash
./tests/run-tier1.sh
```

What this verifies:
- `bash -n` syntax validation across all scripts.
- Human account enumeration (`UID 1000–59999`, valid shell) and `last-user` selection.
- `omarchy-user list` role, `0700` home permission, and provisioning status reporting.
- `rollin --dry-run` makes zero modifications.
- `rollin` installs all drop-ins and passes `verify --installed`.
- Running `rollin` twice is idempotent and preserves the original stock backup checksum.
- `rollout` removes all drop-ins, passes `verify --stock`, and restores `/etc/greetd/config.toml` byte-for-byte.

---

## Tier 2 — Greeter UI Preview (No Logout or Reboot)

Run inside your active Hyprland desktop:

```bash
./tests/preview-greeter.sh
```

Verify:
- The Omarchy logo, theme colours, user picker (`‹ matthew ›`), and password box render cleanly.
- `Up`/`Down` (and `Left`/`Right` when the password field is empty) cycle between `matthew`, `alice`, and `guest`, clearing any partial password input.
- Clicking `‹` and `›` cycles users cleanly.
- `Tab` toggles password visibility; type several characters and verify dots (or plain text when revealed) appear in the password box, and `Backspace` removes them.
- `Enter` shows the simulated progress bar.
- `Escape` closes the preview immediately without affecting your session.

---

## Tier 3 — Live Host Roll-In, Verification, and Roll-Out

### Pre-flight safety checklist
1. Confirm you can switch to a fallback TTY (`Ctrl+Alt+F3`) and log in as your primary admin user.
2. Confirm Tier 1 and Tier 2 have passed.
3. Run a dry-run on the live host first:
   ```bash
   sudo ./bin/omarchy-multiuser-rollin --dry-run
   ```

### Roll-in
1. Roll in (pass `--snapshot` if using Snapper on Btrfs):
   ```bash
   sudo ./bin/omarchy-multiuser-rollin --snapshot
   ```
2. Verify installation state:
   ```bash
   ./bin/omarchy-multiuser-verify --installed
   ```
3. Create a disposable standard test account:
   ```bash
   sudo omarchy-user add testuser --standard
   omarchy-user list
   ```
   Confirm `testuser` has role `standard`, home mode `700`, and provisioning `pending`.

### Live login verification
1. **Reboot** (or switch to `Ctrl+Alt+F3` and run `sudo systemctl restart greetd`) so `greetd` loads the new `/etc/greetd/config.toml`.
   - *Note on LUKS-encrypted installs:* The first Omarchy prompt at boot is the **LUKS disk unlock** (Plymouth). Once unlocked, the **multi-user login screen** appears to choose which user to sign in as.
2. Confirm the multi-user greeter appears with both your primary user and `testuser`.
3. Select `testuser` and sign in.
4. Confirm:
   - Desktop starts normally under Hyprland.
   - `omarchy-provision-user` runs automatically on first login (`~/.local/state/omarchy/done/finalize-user` appears).
   - `ls /home/<primary-user>` is denied (`Permission denied`) if primary home is `0700`.
   - `sudo -v` is denied for `testuser` (standard role).
5. Log out of `testuser` and sign back in as your primary admin account.

### Roll-out (clean rollback to stock Omarchy)
1. Remove the disposable test user (optional):
   ```bash
   sudo omarchy-user remove testuser --delete-home
   ```
2. Roll back to stock Omarchy:
   ```bash
   sudo ./bin/omarchy-multiuser-rollout
   ```
3. Verify stock state:
   ```bash
   ./bin/omarchy-multiuser-verify --stock
   ```
4. Log out or reboot to confirm stock Omarchy login behaviour is fully restored.

### Emergency TTY recovery
If a greeter issue ever prevents graphical login, switch to `Ctrl+Alt+F3`, sign in, and run:

```bash
sudo /usr/local/bin/omarchy-multiuser-rollout
sudo systemctl restart greetd
```

If `/usr/local/bin/omarchy-multiuser-rollout` is unavailable, run:

```bash
sudo omarchy-system-login <your-username> --autologin
sudo systemctl restart greetd
```
