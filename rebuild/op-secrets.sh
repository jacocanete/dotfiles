# shellcheck shell=bash
# 1Password helpers for the wizards, which source this after their own library.
# Every file in secrets.list is one Document item, so it comes back byte for byte.

_OP_ADDED=""

# op_unlock signs in, through the 1Password app where its CLI integration is on.
# Without the app, as on home-dev, it asks for the account until op_lock.
op_unlock() {
  local accounts session address="" email=""
  accounts=$(op account list --format json | jq 'length') || return 1
  if [[ "${accounts:-0}" == 0 ]]; then
    step "In 1Password on another device, open your account's details for the Secret Key."
    ask address "Sign-in address (e.g. my.1password.com):"
    ask email "Email:"
    say "1Password now asks for the Secret Key and the account password."
    _OP_ADDED=1
    session=$(op account add --address "$address" --email "$email" --signin) || return 1
  else
    session=$(op signin) || return 1
  fi
  eval "$session"
  say "Signed in as $(op whoami --format json | jq -r '"\(.email) at \(.url)"')"
}

# op_lock removes an account op_unlock added: its Secret Key must not stay behind.
op_lock() {
  [[ -n "$_OP_ADDED" ]] || return 0
  _OP_ADDED=""
  op signout --forget >/dev/null 2>&1 || op account forget --all >/dev/null 2>&1 || true
  if [[ $(op account list --format json | jq 'length') != 0 ]]; then
    warn "The 1Password account and its Secret Key may still be on this machine. Run: op account forget --all"
  fi
}

# op_id TITLE prints the Document's ID, or nothing when there is none. It fails
# when the lookup itself does, so a dropped connection never creates a duplicate.
op_id() {
  local ids
  ids=$(op document list --cache=false --format json | jq -r --arg t "$1" '.[]? | select(.title == $t) | .id') || return 1
  if [[ "$ids" == *$'\n'* ]]; then
    warn "1Password has more than one '$1'; delete the wrong one and re-run" >&2
    return 1
  fi
  printf '%s' "$ids"
}

# op_fetch TITLE FILE writes the saved file, private to the user. Status 2 means
# 1Password has no such item.
op_fetch() {
  local id
  id=$(op_id "$1") || return 1
  [[ -n "$id" ]] || return 2
  op document get "$id" --out-file "$2" --file-mode 0600 --force >/dev/null
}

# _op_matches ID FILE: does 1Password hold exactly this file? Status 2 means it
# couldn't be read. Compares checksums, so no decrypted copy touches the disk.
_op_matches() {
  local saved
  saved=$(op document get "$1" --cache=false --force | sha256sum) || return 2
  [[ "$saved" == "$(sha256sum <"$2")" ]]
}

# op_save TITLE FILE creates or updates the item, then reads it back to prove it.
# Status 2 means the human kept a different saved version.
op_save() {
  local id rc=0
  id=$(op_id "$1") || return 1
  if [[ -z "$id" ]]; then
    id=$(op document create "$2" --title "$1" --file-name "$(basename "$2")" --format json | jq -er .uuid) || return 1
  else
    _op_matches "$id" "$2" || rc=$?
    case $rc in
      0) say "$1: already up to date"; return 0 ;;
      1) confirm "$1 in 1Password differs from this file. Replace it?" || return 2 ;;
      *) warn "$1: couldn't read the version in 1Password"; return 1 ;;
    esac
    op document edit "$id" "$2" --file-name "$(basename "$2")" >/dev/null || return 1
  fi
  _op_matches "$id" "$2" || { warn "$1: couldn't confirm that 1Password holds this file"; return 1; }
  say "${GREEN}✓${RESET} $1: saved and read back"
}
