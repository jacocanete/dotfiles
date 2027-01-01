#!/usr/bin/env bash
# Checks dotfiles-sync against throwaway repositories and a stand-in ssh.
set -euo pipefail
. "$(dirname "$0")/../git/.local/bin/dotfiles-sync"
set +u
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
git init -q -b main "$T/up"
commit() { echo "$3" >"$1/$2"; git -C "$1" add "$2"; git -C "$1" commit -qm "$3"; }
printf '#!/bin/sh\nexit ${LINK_EXIT:-0}\n' >"$T/up/link.sh"; chmod +x "$T/up/link.sh"; git -C "$T/up" add link.sh
commit "$T/up" a one
git clone -q "$T/up" "$T/m"
export DOTFILES_URL=$T/up DOTFILES_DIR=$T/m
expect() { local want=$1 code=$2 got rc=0; got=$(update) || rc=$?; [[ $got == *"$want"* && $rc == "$code" ]] || { echo "FAIL: wanted '$want' ($code), got '$got' ($rc)"; exit 1; }; echo "ok: $want"; }

expect "already up to date" 0
commit "$T/up" a two; expect "updated" 0
commit "$T/up" a three; echo mine >"$T/m/b"; expect "updated" 0
commit "$T/up" a four; echo mine >"$T/m/a"; expect "uncommitted edits" 1
[[ $(<"$T/m/a") == mine ]] || { echo "FAIL: lost an uncommitted edit"; exit 1; }
git -C "$T/m" checkout -q a; expect "updated" 0
LINK_EXIT=1 expect "FAILED to link" 1
commit "$T/m" c local; expect "unpushed" 2
commit "$T/up" a five; expect "main has moved on" 1
git -C "$T/m" switch -qc other; expect "not on main" 1

git -C "$T/m" switch -q main; git -C "$T/m" reset -q --hard origin/main
touch "$T/m/.git/index.lock"; commit "$T/up" a six; expect "FAILED to merge" 1; rm "$T/m/.git/index.lock"
echo secret >"$T/m/.git/info/exclude"; echo mine >"$T/m/secret"; commit "$T/up" secret theirs; expect "uncommitted edits" 1
[[ $(<"$T/m/secret") == mine ]] || { echo "FAIL: overwrote an ignored file"; exit 1; }
rm "$T/m/secret"; expect "updated" 0

# main: push from one machine, then reach the others over ssh.
git clone -q --bare "$T/up" "$T/origin"; git clone -q "$T/origin" "$T/good"
git -C "$T/m" remote set-url origin "$T/origin"; export DOTFILES_URL=$T/origin
mkdir "$T/bin"; cat >"$T/bin/ssh" <<'S'
#!/usr/bin/env bash
case $* in
  *good*) DOTFILES_DIR=${DOTFILES_DIR%/m}/good exec bash -s ;;
  *off*) echo "ssh: connect to host off port 22: Connection timed out" >&2; exit 255 ;;
  *denied*) echo "denied: Permission denied (publickey)." >&2; exit 255 ;;
esac
S
chmod +x "$T/bin/ssh"; PATH=$T/bin:$PATH
commit "$T/m" d pushed
MACHINES=("$(uname -n) self" "good good" "off off")
out=$(cd / && main) || { echo "FAIL: an offline machine is not an error: $out"; exit 1; }
for want in "$(uname -n): pushed, already up to date" "good: updated" "off: OFFLINE"; do
  [[ $out == *"$want"* ]] || { echo "FAIL: wanted '$want' in: $out"; exit 1; }; echo "ok: $want"
done
[[ $(<"$T/good/d") == pushed ]] || { echo "FAIL: the commit did not arrive"; exit 1; }
MACHINES=("denied denied"); out=$(main) && { echo "FAIL: a refused login must fail"; exit 1; }
[[ $out == *"denied: FAILED over ssh: denied: Permission denied"* ]] || { echo "FAIL: $out"; exit 1; }; echo "ok: refused login"
echo "all passed"
