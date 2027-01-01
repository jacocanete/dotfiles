# Dotfiles

Personal configuration files managed with [GNU Stow](https://www.gnu.org/software/stow/).

## Machines

| Machine | System | Dotfiles | Role |
|---------|--------|----------|------|
| Desktop | [Omarchy](https://omarchy.org) (Arch, Hyprland) | `~/Projects/jacocanete/dotfiles` | Workstation |
| ProBook | Omarchy (Arch, Hyprland) | `~/Projects/jacocanete/dotfiles` | Laptop, same setup as the desktop |
| `home-dev` | Ubuntu 24.04 VM | `~/dotfiles` | Development server for both |

The desktop and ProBook follow [Omarchy machines](#omarchy-machines); `home-dev`
follows [its rebuild steps](#rebuild-home-dev-from-scratch).

## Structure

Each directory is a stow package that mirrors the home directory structure:

```bash
package-name/
└── .config/
    └── package-name/
        └── config-file
```

## Packages

| Package | Description |
|---------|-------------|
| bash | Bash shell configuration |
| zsh | Zsh shell configuration |
| git | Git configuration and ignore patterns |
| nvim | Neovim configuration |
| kitty | Kitty terminal emulator |
| yazi | Yazi file manager |
| zellij | Zellij terminal multiplexer |
| mpd | Music Player Daemon |
| rmpc | Rust MPD Client |
| ssh | SSH client configuration and development VM launcher |
| omarchy | Omarchy on the desktop and ProBook: shortcuts, menu, bar widget, theme hook, bash, and SSH client overrides |
| ddev | Private DNS and HTTPS trust setup for DDEV sites on `home-dev` |
| localwp | Local WP desktop entry |
| agents | Shared global `AGENTS.md` for every coding agent, imported by `~/.claude/CLAUDE.md` and loaded by OpenCode through `instructions` |
| claude | Claude Code settings, status line, skills shared with OpenCode (which also reads `~/.claude/skills`), and the Coolify MCP headers helper |
| opencode | OpenCode configuration, OpenCode-only rules, skills, commands, plugins, and `home-dev` Web service |
| hindsight | Self-hosted coding-agent memory configuration |
| services | `home-dev` user units (9Router, Headroom, diagnostics) and the File Browser stack |
| backup | Nightly restic backup of `home-dev` state to Backblaze B2 |

## Rebuild `home-dev` from scratch

The dotfiles hold the recipe; restic on Backblaze B2 holds the state the recipe
cannot regenerate: all of `$HOME` minus the caches and toolchains listed in
`backup/.config/restic/excludes` (app state and auth, secrets files, and the
DDEV mkcert CA), plus the Hindsight and File Browser Docker volumes.
`~/Projects`, `~/Sites`, and site databases are not backed up: push
repositories to their remotes, and re-clone or re-pull sites after a rebuild.
The Traefik routes for 9router, Hindsight, File Browser and the web UIs are
tracked in the `ddev` package. Hand-made secrets also live off-box as Bitwarden
secure notes, one per file, listed in `secrets.list`: `home-dev restic` (repository
URL, B2 key, restic password) plus the Coolify MCP, Hindsight, Figma, OCR, 9Router
and Firecrawl keys. Run `~/dotfiles/save-secrets-wizard.sh` after adding or rotating
one; the rebuild wizard writes them back before the restore.

SSH keys, the VM's host keys, and the ZeroTier identity are never backed up. A
rebuild generates new ones; the wizard registers them.

On a fresh Ubuntu 24.04 VM, as user `jacocanete` with sudo:

```bash
sudo apt-get update && sudo apt-get install -y git jq stow curl
git clone https://github.com/jacocanete/dotfiles ~/dotfiles
~/dotfiles/bootstrap.sh      # toolchain at pinned versions, then stow
# log out and back in (docker group, zsh)
~/dotfiles/rebuild-wizard.sh # ZeroTier, UFW, SSH keys, Bitwarden, restore
```

`bootstrap.sh` installs the third-party apt repositories tracked under
`ssh/.local/share/home-dev/apt/`, the packages in `packages-home-dev.txt`, and
the release binaries pinned at the top of the script. `restore.sh`, which the
wizard calls, restores the latest snapshots and starts the services.

Backups run nightly from `home-dev-backup.timer`. Set them up once with
`~/dotfiles/setup-backup-wizard.sh`, then check them with:

```bash
systemctl --user list-timers home-dev-backup
journalctl --user -u home-dev-backup
set -a; . ~/.config/restic/env; set +a; restic snapshots --latest 1
```

Volumes are copied while their containers are paused, which gives
crash-consistent database copies.

## Usage

### Install all packages

```bash
cd ~/dotfiles
stow */
```

Leave out `omarchy` or `bash`: both own `~/.bashrc`.

### Omarchy machines

The desktop and ProBook both run Omarchy and keep this repository in
`~/Projects/jacocanete/dotfiles`. The `omarchy` package builds on Omarchy's own
defaults, so back up and remove the files it replaces before stowing:

```bash
sudo pacman -S stow zellij kitty npm
cd ~/Projects/jacocanete/dotfiles
stow --no-folding --target="$HOME" omarchy kitty zellij ssh git ddev nvim
setup-ddev-client
```

Leave the `agents` package out here. Omarchy links every agent (Claude Code, Codex,
OpenCode, and the rest) to `~/.agents/AGENTS.md`, and the `omarchy` package points
that file at the shared `agents/.config/agents/AGENTS.md`. Omarchy's links stay its
own, and `omarchy agent instructions` repairs them.

`git` replaces Omarchy's `~/.config/git/config`. Copy the `personal.pub` and
`work.pub` public keys into `~/.ssh`; 1Password's SSH agent holds the private
keys. Add the `jacocanete.home-dev` widget to the bar in
`~/.config/omarchy/shell.json`, which is not tracked because Omarchy rewrites it.
Chrome keeps its own trust store, so import the DDEV CA there as well.

kitty, Zellij, local Neovim, and Claude Code and Neovim on `home-dev` follow the
Omarchy theme. The `theme-set` hook runs `home-dev theme`, which sends the colors to
`~/.local/share/home-dev-client` and `~/.claude/themes` on the VM.

`kids-mode` covers the screen with a toy that answers every key, click and mouse
movement with colors and sounds, and turns the desktop's shortcuts off. Each
letter sings its part of the ABC song, so A to Z in order sings all of it. Hold
`Ctrl+Shift+Q` for two seconds to leave. In `~/.local/share/kids-mode`,
`make-sounds.py` regenerates the sounds and `make-letters.py` the sung letters.

`hypr/monitors.lua` sets `GDK_SCALE` to 1 for a 1080p monitor; on a high-density
one, comment it out again or Steam and other XWayland apps will be tiny.

### Install specific packages

```bash
stow bash zsh nvim git
```

### Uninstall a package

```bash
stow -D nvim
```

### Re-stow (useful after restructuring)

```bash
stow -R nvim
```

### Connect to the development VM

After stowing the `ssh` package, start the VM if needed and connect with:

```bash
home-dev
```

It attaches to the `dev` Zellij session and reconnects if the connection drops.
Any other arguments run as a remote command, for example `home-dev uptime`.
On Omarchy it also opens projects, DDEV sites, and the VM's files from the
desktop (`Super+D`, or the server icon in the bar); `home-dev --help` lists the
subcommands. Pasting an image into a `home-dev` window in kitty uploads it and
pastes its path.

With Zellij 0.45.1 or newer, input automatically routes into the remote session.
Press `Ctrl-g`, `o`, then `]` to return to the local session.

Upload a local screenshot or other file to the guest with:

```bash
home-dev send /path/to/screenshot.png
```

The file is placed in `~/Uploads` on `home-dev`. The command prints its exact
remote path and copies that path to the local clipboard when `wl-copy` is
available. In the remote OpenCode TUI, paste the path with the terminal's
`Ctrl+Shift+V` shortcut. OpenCode recognizes the pasted image path and adds it
to the prompt as an attachment.

### Development VM network

`home-dev` has its own address on the private `homelab-network`. Use
`10.121.16.20` for SSH and browser access both at home and away. ZeroTier uses
a direct peer path over the physical LAN when possible, so the address does not
need to change on the home network.

| Device | Address | Purpose |
|--------|---------|---------|
| Desktop | `10.121.16.18` | Approved development client |
| ProBook | `10.121.16.127` | Approved development client |
| Phone | `10.121.16.132` | SSH and mosh, OpenCode Web, and HTTPS `dev.test` client |
| `home-dev` | `10.121.16.20` | Stable SSH and browser endpoint |
| `home-dev` | `192.168.122.10` | Libvirt recovery path through `home-server` |
| `home-server` | `10.121.16.22` | Remote VM control path |
| `home-server` | `192.168.1.5` | Home LAN VM control path |

The guest firewall allows inbound traffic from the desktop and ProBook over
ZTNet. The phone can reach VM SSH on TCP 22, mosh on UDP 60000-61000, VM DNS
on TCP/UDP 53, Traefik HTTPS on TCP 443, and OpenCode Web directly on TCP 4096.
It allows only SSH from the libvirt
host and denies other inbound and routed traffic. The tracked `DOCKER-USER`
rules restrict the phone to the original host HTTPS destination, because
Docker-published ports bypass UFW's normal input rules.

`home-server-dev` connects directly to the VM over ZTNet.
`home-server-dev-recovery` reaches the private libvirt address through the host.
The VM's ED25519 host-key fingerprint is
`SHA256:CkqO/QT55NR8mecAjkSAcOEwJE3qXmWUTqyym7oBda0`; clients such as Termius
may show the ECDSA key instead, whose fingerprint is
`SHA256:wnSYSQ3shyqAsxEmsSFzjVPwPUbaMgx6DP02kh80qII`.
The guest keeps its own regular `~/.ssh/config` for its dedicated GitHub keys;
do not replace it with the workstation SSH configuration.

#### Rebuild guest network access

Run these commands inside the Ubuntu guest. Each ZeroTier installation must
generate its own identity; never copy `/var/lib/zerotier-one/identity.*` between
machines.

```bash
curl -sSf https://install.zerotier.com | sudo bash
sudo zerotier-cli join b6ad79b0c8703cd4
sudo zerotier-cli info
```

Authorize the new member in ZTNet, assign the guest `10.121.16.20`, and confirm
that `sudo zerotier-cli listnetworks` reports `OK`. The current network interface
is `ztazsqtda4`; substitute the reported interface name if it differs.

After pulling the dotfiles repository in the guest, configure UFW before
running any browser-facing service:

```bash
sudo apt install ufw mosh
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw default deny routed
sudo ufw allow in on ztazsqtda4 from 10.121.16.18 comment 'desktop via ZTNet'
sudo ufw allow in on ztazsqtda4 from 10.121.16.127 comment 'ProBook via ZTNet'
sudo ufw allow in on ztazsqtda4 from 10.121.16.132 to 10.121.16.20 port 4096 proto tcp comment 'phone to OpenCode web'
sudo ufw allow in on ztazsqtda4 from 10.121.16.132 to 10.121.16.20 port 53 proto udp comment 'phone dev.test DNS'
sudo ufw allow in on ztazsqtda4 from 10.121.16.132 to 10.121.16.20 port 53 proto tcp comment 'phone dev.test DNS'
sudo ufw allow in on ztazsqtda4 from 10.121.16.132 to 10.121.16.20 port 22 proto tcp comment 'phone SSH'
sudo ufw allow in on ztazsqtda4 from 10.121.16.132 to 10.121.16.20 port 60000:61000 proto udp comment 'phone mosh'
sudo ufw allow in on enp1s0 from 192.168.122.1 to any port 22 proto tcp comment 'libvirt host recovery SSH'
sudo ufw route allow in on ztazsqtda4 from 10.121.16.18 comment 'desktop to containers'
sudo ufw route allow in on ztazsqtda4 from 10.121.16.127 comment 'ProBook to containers'
sudo install -o root -g root -m 0640 ~/dotfiles/ssh/.local/share/home-dev/ufw-after.rules /etc/ufw/after.rules
sudo ufw --force enable
```

Verify the resulting policy with:

```bash
sudo zerotier-cli listnetworks
sudo zerotier-cli peers
sudo ufw status verbose
sudo iptables -S DOCKER-USER
```

The phone connects with Termius to `jacocanete@10.121.16.20` using key
authentication, with Mosh enabled for the host. Mosh keeps the terminal alive
across network changes and sleep. `.zshrc` attaches phone logins to a
`phone` Zellij session with the compact layout, no pane frames, and the
simplified UI, so work also survives a lost Mosh session. The guest accepts
only public-key SSH logins.

Use `ssh home-server-dev-recovery` if ZTNet or UFW configuration needs repair.
As an emergency rollback from that recovery session, run `sudo ufw disable`.

The guest firewall allows the desktop and ProBook by address, so a reinstalled
machine has a new ZeroTier identity and must be given its old address in ZTNet
before `home-dev` accepts it. Verify the VM fingerprint on first connection.

#### Browser-facing projects

Bind ordinary development servers to `0.0.0.0` or `10.121.16.20` and open
`http://10.121.16.20:<port>` on an approved client. Browser-side frontend code
must not call a backend at `localhost`, because that resolves on the client.
Prefer relative `/api` requests and a frontend development proxy to a backend
that can remain VM-local.

DDEV sites use private wildcard DNS through `home-dev` and names under
`dev.test`, such as `https://wp-theme-star-engineer.dev.test`. ZTNet distributes
the `dev.test` search domain and `10.121.16.20` DNS server. The desktop and
ProBook install persistent split DNS and trust the DDEV certificate
authority with:

```bash
cd ~/Projects/jacocanete/dotfiles
stow --no-folding --target="$HOME" ddev
setup-ddev-client
```

The machine must already be authorized and online in `homelab-network`. The
script exits with join instructions otherwise; it does not join or modify
NetworkManager. It discovers the ZeroTier interface, enables managed DNS,
installs a `systemd-resolved` split-DNS service, verifies the pinned DDEV CA
fingerprint, updates the system trust store, and tests the site. Normal internet
DNS remains unchanged because only `~dev.test` is routed through `home-dev`.

### Zellij and OpenCode Web on `home-dev`

Open `https://zellij.dev.test` or `https://opencode.dev.test` from an approved
ZeroTier client. These names require the running DDEV Traefik router and its
local CA trusted on the client. The desktop and ProBook install it with
`setup-ddev-client`;
Android needs its CA installed separately. Traefik terminates trusted client
TLS and proxies WebSockets to the two host services.

Zellij Web is token-authenticated. Create a token only from a private terminal;
Zellij prints it once and retains only its native token database entry:

```bash
zellij web --create-token --token-name home-dev
zellij web --list-tokens
zellij web --revoke-token home-dev
```

Use a new token after revocation. Never save tokens in dotfiles, units, shell
history, or logs. The service itself needs no token. Deploy both services and
DDEV routes with:

```bash
stow --no-folding --restow --dir="$HOME/dotfiles" --target="$HOME" zellij opencode ddev
sudo install -o root -g root -m 0640 \
  "$HOME/dotfiles/ssh/.local/share/home-dev/ufw-after.rules" /etc/ufw/after.rules
sudo ufw reload
ddev poweroff && ddev start --all
systemctl --user daemon-reload
systemctl --user enable --now zellij-web.service opencode-web.service
```

A root-owned `ddev-router-firewall` reconciler inspects the live
`ddev-router` container and authorizes its current `ddev_default` address only
when its name, DDEV platform label, image family, and one-network shape match.
Its nftables set is empty on Docker errors, router absence, or event-stream loss.
The matching UFW rule allows only that address on the DDEV bridge to host TCP
`4096` and `8082`. The phone's separate `DOCKER-USER` exception permits only
the original host HTTPS port to reach the Docker-published Traefik router.

Install the root artifacts after stowing `ssh`, then enable their service and
backstop timer:

```bash
sudo install -d -o root -g root -m 0755 /usr/local/libexec/ddev-router-firewall
sudo install -o root -g root -m 0755 \
  "$HOME/.local/share/home-dev/ddev-router-firewall/reconcile" \
  "$HOME/.local/share/home-dev/ddev-router-firewall/watch" \
  /usr/local/libexec/ddev-router-firewall/
sudo install -o root -g root -m 0755 \
  "$HOME/.local/share/home-dev/ddev-router-firewall/ufw-after.init" \
  /etc/ufw/after.init
sudo install -o root -g root -m 0644 \
  "$HOME/.local/share/home-dev/ddev-router-firewall/"*.service \
  "$HOME/.local/share/home-dev/ddev-router-firewall/"*.timer \
  /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now ddev-router-firewall.service \
  ddev-router-firewall-events.service \
  ddev-router-firewall-reconcile.timer
sudo ufw reload
```

Router Compose changes such as the retained DDEV CA mount require `ddev poweroff`
then `ddev start --all`; ordinary DDEV project starts only push dynamic routes.

Inspect or restart Zellij Web with:

```bash
systemctl --user status zellij-web.service
systemctl --user restart zellij-web.service
zellij web --status --ip 10.121.16.20 --port 8082
```

Roll back the clean hostnames with `systemctl --user disable --now
zellij-web.service`, remove the tracked DDEV route and router override, restow
`ddev`, reload UFW after restoring its prior rules, then `ddev poweroff && ddev
start --all`. Direct OpenCode remains available at `http://10.121.16.20:4096`
for the approved clients and phone while the service is running.

The OpenCode service starts with
the VM and retries until the guest's ZeroTier address is ready. It binds only to
`10.121.16.20`; do not change it to `0.0.0.0`, enable mDNS, or expose the port
through a public proxy.

This endpoint uses ZTNet, source-scoped UFW rules, and OpenCode V2's built-in
authentication. An approved client can use OpenCode to read files and run
commands as the guest user. The phone also reaches Traefik HTTPS and VM DNS;
the desktop and ProBook retain broader development access.

Deploy and enable the tracked service inside the guest:

```bash
stow --no-folding --restow --dir="$HOME/dotfiles" --target="$HOME" opencode
sudo loginctl enable-linger "$USER"
systemctl --user daemon-reload
systemctl --user enable --now opencode-web.service
```

`--no-folding` keeps systemd's machine-local enablement link outside the
dotfiles repository. The service adds the FNM path, optionally loads the
guest-only `~/.secrets` file for MCP credentials, and keeps OpenCode V2's
built-in Web authentication enabled.

Inspect or restart it with:

```bash
systemctl --user status opencode-web.service
journalctl --user-unit opencode-web.service
systemctl --user restart opencode-web.service
```

Disable remote OpenCode access without changing the firewall rule with:

```bash
systemctl --user disable --now opencode-web.service
```

### OpenCode and Hindsight

The OpenCode package includes the global agents, commands, skills, and model
configuration. Hindsight runs locally in Docker and stores its database in a
named volume; only its portable configuration is tracked.

Deploy both packages without folding their directories so machine-local files
can coexist with the tracked symlinks:

```bash
stow --no-folding --restow --dir="$HOME/dotfiles" --target="$HOME" hindsight opencode
```

The `9router-web-search` and `9router-web-fetch` skills call a `9r` wrapper that
reads its endpoint and key from the environment. Point `~/.zshenv` at the
instance, since OpenCode runs tools in non-interactive shells that never read
`~/.zshrc`, and keep the file owner-only and untracked:

```bash
cat > "$HOME/.zshenv" <<'SH'
export NINEROUTER_URL="https://9router.example.com"
export NINEROUTER_KEY="..."
SH
chmod 600 "$HOME/.zshenv"
ln -sf "$HOME/.config/opencode/skills/9router-web-search/scripts/9r" "$HOME/.local/bin/9r"
```

Create the owner-only credential file from the tracked template and set both
keys to the 9Router API key. Never commit this file:

```bash
test -e "$HOME/.config/hindsight/credentials.env" || \
  install -m 0600 \
    "$HOME/.config/hindsight/credentials.env.example" \
    "$HOME/.config/hindsight/credentials.env"
```

Start the pinned Hindsight 0.10.0 server and install the pinned coding-agent
integration for OpenCode:

```bash
docker compose -f "$HOME/.config/hindsight/compose.yaml" up -d
npx -y @vectorize-io/hindsight-coding-agents@0.6.1 \
  install opencode \
  --server self-hosted \
  --api-url http://127.0.0.1:8888
```

The installer stages generated runtime files under `~/.hindsight/coding-agents`.
Its runtime, logs, memory database, and credentials remain machine-local.

The `opencode` package also auto-discovers the local OpenCodeReview plugin. Stow
deploys only `~/.opencodereview/config.example.json`; it never replaces the
machine-local `config.json`. Create the credential file only when it is absent,
then replace the placeholder with the 9Router API key:

```bash
test -e "$HOME/.opencodereview/config.json" || \
  install -m 0600 \
    "$HOME/.opencodereview/config.example.json" \
    "$HOME/.opencodereview/config.json"
```

The template explicitly excludes the installed `providers.openai` credential
entry and all live keys. It configures the custom 9Router OpenAI-compatible
provider with `X-9Router-Token-Saver` set to `off`.

Quit and restart OpenCode after installation, then verify the merged configuration:

```bash
opencode debug config
```

### Rotating the 9Router API key

One key authenticates OpenCode's model calls, the `9r` web search and fetch
wrapper, and Hindsight's extraction and reflection. It is stored in three
machine-local files, none of them tracked, so every copy has to be replaced
together.

1. In the 9Router dashboard, issue a new key and delete the old one.
2. Set `NINEROUTER_KEY` in `~/.zshenv`.
3. Set `HINDSIGHT_API_LLM_API_KEY` and `HINDSIGHT_API_REFLECT_LLM_API_KEY` in
   `~/.config/hindsight/credentials.env`.
4. Update OpenCode's own credential store with `opencode auth login`, then
   choose 9Router.
5. Restart both consumers, then quit and restart OpenCode:

```bash
docker compose -f "$HOME/.config/hindsight/compose.yaml" up -d
```

Verify that the new key is accepted and the old one is not:

```bash
curl -s -o /dev/null -w '%{http_code}\n' "$NINEROUTER_URL/v1/models" \
  -H "Authorization: Bearer $NINEROUTER_KEY"          # expect 200
curl -s -o /dev/null -w '%{http_code}\n' "$NINEROUTER_URL/v1/models" \
  -H "Authorization: Bearer <old-key>"                # expect 401
```

Issuing a new key does not revoke the old one. Check for the 401 explicitly.

### GitHub identities in `home-dev`

The shared Git config rewrites short remote names while the guest's machine-local
SSH config selects a dedicated key for each GitHub account:

| Prefix | GitHub destination | Guest identity |
|--------|--------------------|----------------|
| `jc:` | `jacocanete/<repository>` | Personal VM key |
| `di:` | `digitalimpulse/<repository>` | Work VM key |
| `dd:` | `demanddrive/<repository>` | Work VM key |

For example:

```bash
git clone jc:dotfiles ~/Projects/jacocanete/dotfiles
git clone dd:wp-theme-demanddrive-gtm ~/Projects/digitalimpulse/wp-theme-demanddrive-gtm
```

Authentication follows the remote prefix, but commit identity follows the local
path. Keep work repositories under `~/Projects/digitalimpulse/`; cloning a `dd:`
remote elsewhere does not by itself select the work author or signing key.

The guest uses `~/.ssh/home-dev-github-ed25519` for personal GitHub access and
`~/.ssh/home-dev-work-github-ed25519` for work access. Both are guest-only,
independently revocable keys. Never copy workstation or guest private keys to
another machine. Register only each `.pub` file with its corresponding GitHub
account as an authentication and signing key, including organization SSO when
required.

The machine-local `~/.config/git/local` selects the guest personal signing key.
Its final conditional include loads `~/.config/git/digitalimpulse/local` for work
repositories so that it overrides the shared workstation signing key. These
files and the guest's `~/.ssh/config` intentionally remain outside the tracked
dotfiles.

Verify both identities with:

```bash
ssh -T personalgit
ssh -T workgit
git config user.email
git config user.signingkey
```

### DDEV WordPress

WordPress development runs in DDEV on `home-dev`. The DDEV router binds to the
VM's private interfaces on ports 80 and 443, while UFW restricts access to
approved ZTNet clients. Project names automatically become `dev.test` domains;
WordPress theme sites use the theme repository slug as the project name.

```bash
cd ~/Sites/wp-theme-star-engineer
ddev start
ddev describe
ddev wp plugin list
ddev snapshot
```

The Star Engineering site is available at:

```text
https://wp-theme-star-engineer.dev.test
```

Keep browser-side requests relative and run WordPress commands through
`ddev wp`. DDEV stores project configuration in `.ddev/` and database state in
Docker volumes; use `ddev export-db` for portable database backups.

### Yazi on Ubuntu

Ubuntu 24.04 does not provide Yazi in its default repositories. Install the
official stable repository after verifying its downloaded keyring is not empty:

```bash
curl -fL --retry 5 --retry-all-errors \
  -o /tmp/yazi-keyring.gpg \
  https://yazi-rs.github.io/builds/yazi-keyring.gpg
test -s /tmp/yazi-keyring.gpg
gpg --batch --show-keys --with-subkey-fingerprint /tmp/yazi-keyring.gpg
sudo install -o root -g root -m 0644 /tmp/yazi-keyring.gpg /usr/share/keyrings/yazi-keyring.gpg
printf '%s\n' 'deb [signed-by=/usr/share/keyrings/yazi-keyring.gpg] https://yazi-rs.github.io/builds/ stable main' \
  | sudo tee /etc/apt/sources.list.d/yazi.list >/dev/null
rm /tmp/yazi-keyring.gpg
sudo apt update
sudo apt install yazi
stow --dir=~/dotfiles --target=~ --restow yazi
```

The expected primary key fingerprint is
`B77B 412E 5B65 3539 B786 95DC 9243 8579 6056 0E6C`; its signing subkey ends
in `3C761BB7F5D34304`. The stable package includes Yazi's media and document
preview dependencies. Verify the binary and shared theme with `yazi --version`.

## Adding New Configurations

### For ~/.config applications

```bash
# Create package structure
mkdir -p package-name/.config/package-name

# Move existing config
mv ~/.config/package-name/* package-name/.config/package-name/

# Remove original directory
rmdir ~/.config/package-name

# Stow the package
stow package-name
```

### For home directory dotfiles

```bash
# Create package
mkdir package-name

# Move the dotfile
mv ~/.dotfile package-name/

# Stow
stow package-name
```

### For nested paths (e.g., ~/.local/share)

```bash
mkdir -p package-name/.local/share/applications
mv ~/.local/share/applications/app.desktop package-name/.local/share/applications/
stow package-name
```

## Dependencies

- [GNU Stow](https://www.gnu.org/software/stow/)

```bash
# Omarchy (desktop and ProBook)
sudo pacman -S stow

# Ubuntu (home-dev)
sudo apt install stow
```
