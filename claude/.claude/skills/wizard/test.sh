#!/usr/bin/env bash
# Checks what WIZARD_WAIT=1 reports for each way a wizard can end.
# Needs tmux, which stands in for the Omarchy window.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d)
export TMUX_TMPDIR="$dir"
trap 'tmux kill-server 2>/dev/null || true; rm -rf "$dir"' EXIT
unset TMUX SSH_CONNECTION HERDR_ENV HC_TERMINAL_ID WIZARD_WINDOW WIZARD_INLINE WIZARD_RESULT
export WAYLAND_DISPLAY=test ENV_FILE="$dir/env"

mkdir "$dir/bin"
# Without gum the prompts are plain reads, which tmux can answer.
printf '#!/bin/bash\nPATH=%q exec tmux new-session -d -s wizard "$1"\n' "$PATH" \
  >"$dir/bin/omarchy-launch-floating-terminal-with-presentation"
chmod +x "$dir/bin/"*
export PATH="$dir/bin:$PATH"

sed '/^# STAGES: author/,$d; s/command -v gum /command -v no-gum /' "$here/template.sh" >"$dir/wizard.sh"
cat >>"$dir/wizard.sh" <<'EOF'
TOTAL_STAGES=1
trap 'true' EXIT   # a wizard's own trap must not lose the result
stage "Only stage"
ask NAME "Name:"
ask_secret TOKEN "Token:"
write_env TOKEN "$TOKEN"
[[ "$NAME" != fail ]] || exit 7
[[ "$NAME" != early ]] || exit 0
finish
EOF

# check NAME EXPECTED_STATUS EXPECTED_TEXT ACTION...
check() {
  local name="$1" status="$2" text="$3" rc=0 pid; shift 3
  tmux kill-server 2>/dev/null || true
  rm -f "$ENV_FILE"
  WIZARD_WAIT=1 timeout 20 bash "$dir/wizard.sh" >"$dir/out" 2>&1 </dev/null &
  pid=$!
  for _ in {1..50}; do
    if tmux capture-pane -pt wizard 2>/dev/null | grep -q Name:; then break; fi
    sleep 0.1
  done
  "$@"
  wait "$pid" || rc=$?
  if [[ "$rc" != "$status" ]] || ! grep -qF "$text" "$dir/out" || grep -q hunter2 "$dir/out"; then
    printf 'FAIL %s (exit %s)\n' "$name" "$rc"; cat "$dir/out"; exit 1
  fi
  printf 'ok   %s\n' "$name"
}
answer() { tmux send-keys -t wizard "$1" Enter; sleep 0.5; tmux send-keys -t wizard hunter2 Enter; }

check finished 0 'Wizard result: finished' answer Ada
grep -qF 'answer NAME: Ada' "$dir/out"
grep -qF 'secret TOKEN: provided' "$dir/out"
grep -qx 'TOKEN=hunter2' "$ENV_FILE"
check failed 7 'failed (exit 7)' answer fail
check early 1 'ended early' answer early
check ctrl-c 130 'cancelled (Ctrl-C)' tmux send-keys -t wizard C-c
check closed 129 'cancelled (window closed)' tmux kill-session -t wizard
check killed 129 'cancelled (window closed)' eval 'pkill -KILL -s "$(tmux display -pt wizard "#{pane_pid}")"'

# In the Herdr app it opens in the tab of the terminal that started it.
cat >"$dir/bin/hc" <<'EOF'
#!/bin/bash
if [[ "$1" == get ]]; then
  echo '{"labels":{"herdr.space":"sp1","herdr.tab":"tb1"}}'
else
  printf '%s\n' "$*" >"$TMUX_TMPDIR/hc-args"
  while [[ "$1" != -- ]]; do shift; done; shift
  tmux new-session -d -s wizard "$@"
fi
EOF
chmod +x "$dir/bin/hc"
HC_TERMINAL_ID=t7 check app-pane 0 'open in a new pane in this tab' answer Ada
grep -qF -- '--label herdr.space=sp1 --label herdr.tab=tb1' "$dir/hc-args"

# With nowhere to open, it must stop rather than blank out saved values.
echo TOKEN=keep >"$ENV_FILE"
rc=0
WIZARD_INLINE=1 WIZARD_WAIT=1 bash "$dir/wizard.sh" >"$dir/out" 2>&1 </dev/null || rc=$?
if [[ "$rc" != 1 ]] || ! grep -q 'never started' "$dir/out" || ! grep -qx TOKEN=keep "$ENV_FILE"; then
  printf 'FAIL no window (exit %s)\n' "$rc"; cat "$dir/out"; exit 1
fi
printf 'ok   no window\n'
