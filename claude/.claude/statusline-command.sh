#!/usr/bin/env bash
# Mirrors the oh-my-zsh robbyrussell prompt (~/.zshrc has no explicit PS1), then appends plugin badges.
input=$(cat)
dir=$(echo "$input" | jq -r '.workspace.current_dir // .cwd')
out=$(printf '\033[1;32m➜\033[0m  \033[36m%s\033[0m' "$(basename "$dir")")

branch=$(git -C "$dir" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null \
  || git -C "$dir" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
if [ -n "$branch" ]; then
  dirty=""
  [ -n "$(git -C "$dir" --no-optional-locks status --porcelain 2>/dev/null)" ] && dirty=$(printf ' \033[33m✗\033[0m')
  out="$out$(printf ' \033[1;34mgit:(\033[31m%s\033[34m)\033[0m' "$branch")$dirty"
fi

# Each plugin creates and refreshes its badge script only when statusLine.command
# names it, so settings.json passes both paths as arguments.
for script in "$@"; do
  badge=$(echo "$input" | bash "$script" 2>/dev/null)
  [ -n "$badge" ] && out="$out $badge"
done
printf '%s' "$out"
