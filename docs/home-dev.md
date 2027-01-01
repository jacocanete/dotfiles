# Working on `home-dev`

## Connect to the development VM

From the desktop or ProBook, start the VM if needed and connect with:

```bash
home-dev
```

It opens Herdr on the VM, with a workspace per project, and reconnects if the
connection drops.
Any other arguments run as a remote command, for example `home-dev uptime`.
On Omarchy it also opens projects, DDEV sites, and the VM's files from the
desktop (`Super+D`, or the server icon in the bar); `home-dev --help` lists the
subcommands. Pasting an image into a `home-dev` window in kitty uploads it and
pastes its path.

Herdr's shortcuts start with `Ctrl+Space`; `Ctrl+Space`, then `d` detaches and
leaves everything running.

Upload a local screenshot or other file to the guest with:

```bash
home-dev send /path/to/screenshot.png
```

The file is placed in `~/Uploads` on `home-dev`. The command prints its exact
remote path and copies that path to the local clipboard when `wl-copy` is
available. In the remote OpenCode TUI, paste the path with the terminal's
`Ctrl+Shift+V` shortcut. OpenCode recognizes the pasted image path and adds it
to the prompt as an attachment.

## GitHub identities in `home-dev`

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

## DDEV WordPress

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

## OpenCode

The OpenCode package includes the global agents, commands, skills, and model
configuration.

`link.sh` links it. It also auto-discovers the local OpenCodeReview plugin. Stow
deploys only `~/.opencodereview/config.example.json`; it never replaces the
machine-local `config.json`. Create the credential file only when it is absent,
then replace the placeholder with your provider's URL, model and API key:

```bash
test -e "$HOME/.opencodereview/config.json" || \
  install -m 0600 \
    "$HOME/.opencodereview/config.example.json" \
    "$HOME/.opencodereview/config.json"
```

The template explicitly excludes the installed `providers.openai` credential
entry and all live keys. It describes one custom OpenAI-compatible provider.

Quit and restart OpenCode after installation, then verify the merged configuration:

```bash
opencode debug config
```
