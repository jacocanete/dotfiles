#!/usr/bin/env bash
# Link the packages this machine uses into $HOME. Safe to re-run.
# Usage: link.sh [home-dev|omarchy]   (default: work it out)
set -euo pipefail

DOT=$(cd "$(dirname "$0")" && pwd)
machine=${1:-}
if [[ -z $machine ]]; then
  if [[ $(uname -n) == home-dev ]]; then machine=home-dev
  elif [[ -d /usr/share/omarchy ]]; then machine=omarchy
  fi
fi

case $machine in
  # No ssh: home-dev keeps its own ~/.ssh/config, restored from backup.
  home-dev) packages=(agents claude ddev git herdr home-dev lazygit nvim opencode yazi zsh) ;;
  # No agents or claude: Omarchy links the first itself, and setup-claude the second.
  omarchy) packages=(ddev git kitty nvim omarchy ssh zellij) ;;
  *) echo "link.sh: unknown machine; pass home-dev or omarchy" >&2; exit 1 ;;
esac

stow --no-folding --restow -d "$DOT" -t "$HOME" "${packages[@]}"
moved_units=()
# stow leaves links behind when a file moves to a package this machine does not use.
for dir in "$HOME"/{.agents,.claude,.codex,.config,.local,.opencodereview,.ssh}; do
  [[ -d $dir ]] || continue
  while IFS= read -r -d '' link; do
    [[ $(readlink -m "$link") == "$DOT"/* ]] || continue
    rm -v -- "$link"
    # systemctl enable links to the unit's path in here, so a moved unit would stay off after a reboot.
    if [[ $link == */systemd/user/*.wants/* && -e $HOME/.config/systemd/user/${link##*/} ]]; then
      moved_units+=("${link##*/}")
    fi
  done < <(find "$dir" -name node_modules -prune -o -xtype l -print0)
done
if ((${#moved_units[@]})); then
  systemctl --user daemon-reload
  systemctl --user enable "${moved_units[@]}"
fi
echo "linked for $machine: ${packages[*]}"
