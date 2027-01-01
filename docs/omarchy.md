# Omarchy machines

The desktop and ProBook both run Omarchy and keep this repository in
`~/Projects/jacocanete/dotfiles`. The `omarchy` package builds on Omarchy's own
defaults, so back up and remove the files it replaces before stowing:

```bash
sudo pacman -S stow zellij kitty npm
cd ~/Projects/jacocanete/dotfiles
./link.sh
setup-ddev-client
```

Leave the `agents` package out here. Omarchy links every agent (Claude Code, Codex,
OpenCode, and the rest) to `~/.agents/AGENTS.md`, and the `omarchy` package points
that file at the shared `agents/.config/agents/AGENTS.md`. Omarchy's links stay its
own, and `omarchy agent instructions` repairs them.

Leave `claude` out too. `setup-claude` links its skills and installs the plugins,
MCP servers, and tools `home-dev` has, without copying credentials. These machines use
`omarchy/.claude/settings.json`, which is `home-dev`'s settings without the GitButler
pane, so make settings changes in both files.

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

`windows-mode` quits Chrome, Slack and 1Password, starts Omarchy's Windows VM if
enough memory is free, and reopens them once the VM has shut down. Install the VM
first with `omarchy windows vm install`; the memory check assumes an 8G guest.
It is the launcher's only "Windows" entry: Omarchy's own, which skips those checks,
is hidden with `NoDisplay=true` in `~/.local/share/applications/windows-vm.desktop`.
Reinstalling the VM rewrites that file, so add the line again afterwards.

`hypr/monitors.lua` sets `GDK_SCALE` to 1 for a 1080p monitor; on a high-density
one, comment it out again or Steam and other XWayland apps will be tiny.
