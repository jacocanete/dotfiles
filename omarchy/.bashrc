# Omarchy environment (OMARCHY_PATH + PATH), needed even for non-interactive shells
[[ -r /usr/share/omarchy/default/bash/env-bootstrap ]] && source /usr/share/omarchy/default/bash/env-bootstrap

# If not running interactively, don't do anything else (leave this above the rc source)
[[ $- != *i* ]] && return

# All the default Omarchy aliases and functions
# (don't mess with these directly, just overwrite them here!)
source "$OMARCHY_PATH/default/bash/rc"

# Add your own exports, aliases, and functions here.
#
# Make an alias for invoking commands you use constantly
# alias p='python'

# Mark kitty windows running zellij, so pasting an image into a nested home-dev
# session uploads it (see `home-dev paste` and ~/.config/kitty/kitty.conf)
zellij() {
  local rc
  [[ -t 1 && -z $ZELLIJ ]] && printf '\e]1337;SetUserVar=local_zellij=MQ==\a'
  command zellij "$@"; rc=$?
  [[ -t 1 && -z $ZELLIJ ]] && printf '\e]1337;SetUserVar=local_zellij=\a'
  return $rc
}

# Herdr can draw images, but Claude Code doesn't recognise the terminal name it
# reports (anthropics/claude-code#101306). HERDR_ENV marks the terminal Herdr,
# HC_TERMINAL_ID the Herdr app, whose background chats lose the terminal name.
if [[ "$HERDR_ENV" == 1 || -n "$HC_TERMINAL_ID" ]]; then
  export CLAUDE_CODE_FORCE_TERMINAL_IMAGES=1 CLAUDE_CODE_IMAGE_THUMBNAILS=1
fi
