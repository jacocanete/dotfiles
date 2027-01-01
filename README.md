# Dotfiles

Configuration for three machines, linked into `$HOME` with
[GNU Stow](https://www.gnu.org/software/stow/). All three use the `main` branch.

| Machine | System | This repository |
|---------|--------|-----------------|
| Desktop | [Omarchy](https://omarchy.org) (Arch, Hyprland) | `~/Projects/jacocanete/dotfiles` |
| ProBook | Omarchy, same setup as the desktop | `~/Projects/jacocanete/dotfiles` |
| `home-dev` | Ubuntu 24.04 VM where development runs | `~/dotfiles` |

## Change something

1. Edit the file here or through its link in `$HOME`; they are the same file.
2. Commit.
3. Run `dotfiles-sync`. It pushes `main`, then pulls and relinks on all three machines.

`dotfiles-sync` reports each machine. It skips one with uncommitted edits to the same
files, and one that is off catches up at the next sync.

## What is where

Each folder mirrors `$HOME`: `kitty/.config/kitty/kitty.conf` is linked to
`~/.config/kitty/kitty.conf`. `link.sh` lists the folders each machine links.

**All three machines**

| Folder | Holds |
|--------|-------|
| `ddev` | DNS and HTTPS setup for DDEV sites on `home-dev` |
| `git` | Git configuration, and `dotfiles-sync` |
| `nvim` | Neovim |

**`home-dev` only**

| Folder | Holds |
|--------|-------|
| `home-dev` | The server itself: nightly backup, diagnostics, firewall, DNS, apt sources |
| `herdr` | Herdr, the terminal workspace for coding agents |
| `lazygit` | Lazygit |
| `opencode` | OpenCode: rules, commands, skills, plugins |
| `yazi` | Yazi file manager theme |
| `zsh` | Zsh |

**Desktop and ProBook only**

| Folder | Holds |
|--------|-------|
| `omarchy` | Shortcuts, menu, bar widget, bash, the `home-dev` command, `kids-mode`, `windows-mode` |
| `kitty` | Kitty terminal |
| `ssh` | SSH client configuration. `home-dev` keeps its own, outside this repository |
| `zellij` | Zellij |

**All three, linked differently on Omarchy**

| Folder | Holds | On Omarchy |
|--------|-------|------------|
| `agents` | `AGENTS.md`, the rules every coding agent reads | Omarchy links it, through `omarchy/.agents` |
| `claude` | Claude Code settings, status line and skills | `setup-claude` links it. Settings come from `omarchy/.claude/settings.json` instead |

**Not linked**

| Folder | Holds |
|--------|-------|
| `claude-mods` | Claude Code add-ons, loaded by path from its settings |
| `herdr-plugins` | Herdr add-ons, turned on per machine with `herdr plugin` |
| `rebuild` | Scripts and lists that rebuild `home-dev` from scratch |
| `docs` | The guides below |
| `tests` | Check for `dotfiles-sync` |

## Add something

- **A file for a program listed above:** put it in that folder, at its path under `$HOME`.
- **A new program:** make a folder for it, add the folder to the right list in `link.sh`
  and to the tables above, then move the existing file in and run `./link.sh`.
- **A new Claude skill:** put it in `claude/.claude/skills/`, and run `setup-claude` on the
  Omarchy machines after the sync.
- **A Claude setting:** change both settings files.

This repository is public, so secrets stay out of it. `rebuild/secrets.list` names where
they live.

## Guides

- [Working on `home-dev`](docs/home-dev.md): connecting, GitHub identities, DDEV, OpenCode
- [Omarchy machines](docs/omarchy.md): first setup, themes, `kids-mode`, `windows-mode`
- [Network](docs/network.md): addresses, firewall, private DNS, recovery
- [Rebuild `home-dev`](docs/rebuild.md): from a fresh VM, and its backups
