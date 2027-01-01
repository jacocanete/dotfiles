# Rebuild `home-dev` from scratch

The dotfiles hold the recipe; restic on Backblaze B2 holds the state the recipe
cannot regenerate: all of `$HOME` minus the caches and toolchains listed in
`home-dev/.config/restic/excludes` (app state and auth, secrets files, and the
DDEV mkcert CA). Docker volumes are not backed up.
`~/Projects`, `~/Sites`, and site databases are not backed up: push
repositories to their remotes, and re-clone or re-pull sites after a rebuild.
Hand-made secrets also live off-box as 1Password Documents, one per file,
listed in `rebuild/secrets.list`: `home-dev restic` (repository
URL, B2 key, restic password) plus the Coolify MCP, Figma, OCR and
Firecrawl keys. Run `~/dotfiles/rebuild/save-secrets-wizard.sh` after adding or rotating
one; the rebuild wizard writes them back before the restore.

SSH keys, the VM's host keys, and the ZeroTier identity are never backed up. A
rebuild generates new ones; the wizard registers them.

On a fresh Ubuntu 24.04 VM, as user `jacocanete` with sudo:

```bash
sudo apt-get update && sudo apt-get install -y git jq stow curl
git clone https://github.com/jacocanete/dotfiles ~/dotfiles
~/dotfiles/rebuild/bootstrap.sh      # toolchain at pinned versions, then stow
# log out and back in (docker group, zsh)
~/dotfiles/rebuild/rebuild-wizard.sh # ZeroTier, UFW, SSH keys, 1Password, restore
```

`bootstrap.sh` installs the third-party apt repositories tracked under
`home-dev/.local/share/home-dev/apt/`, the packages in `rebuild/packages-home-dev.txt`, and
the release binaries pinned at the top of the script. `restore.sh`, which the
wizard calls, restores the latest snapshots and starts the services.

The tracked Yazi apt key's fingerprint is
`B77B 412E 5B65 3539 B786 95DC 9243 8579 6056 0E6C`.

Backups run nightly from `home-dev-backup.timer`. Set them up once with
`~/dotfiles/rebuild/setup-backup-wizard.sh`, then check them with:

```bash
systemctl --user list-timers home-dev-backup
journalctl --user -u home-dev-backup
set -a; . ~/.config/restic/env; set +a; restic snapshots --latest 1
```
