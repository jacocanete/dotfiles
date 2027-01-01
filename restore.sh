#!/usr/bin/env bash
# Restore home-dev state from the latest restic snapshots onto a VM that
# bootstrap.sh already built, then start the services. Run as the same user.
set -euo pipefail

DOT=$(cd "$(dirname "$0")" && pwd)
set -a
. "$HOME/.config/restic/env"
set +a
export PATH=$HOME/.local/bin:$PATH

UNITS=(home-dev-diagnostics home-dev-backup.timer)

echo "==> stop services so they cannot write over restored state"
systemctl --user stop "${UNITS[@]}" opendesign 2>/dev/null || true

echo "==> files"
# Snapshots hold absolute paths, so restoring at / puts everything back in place.
restic restore latest --tag files --host home-dev --target /

echo "==> trust the restored DDEV CA locally"
# Clients already trust this CA; a regenerated one would break every dev.test certificate.
mkcert -install

echo "==> re-link dotfiles over restored files"
stow --no-folding --restow --ignore='^/\.ssh' -d "$DOT" -t "$HOME" \
  agents backup claude ddev git herdr lazygit nvim opencode services ssh yazi zsh

echo "==> services"
systemctl --user daemon-reload
systemctl --user enable "${UNITS[@]}"
# restart, not start: picks up EnvironmentFiles and state restored above.
systemctl --user restart "${UNITS[@]}"
if [[ -e $HOME/.config/systemd/user/opendesign.service ]]; then
  systemctl --user enable opendesign && systemctl --user restart opendesign
fi

echo "Restore complete. Re-clone projects and re-pull DDEV sites as needed."
