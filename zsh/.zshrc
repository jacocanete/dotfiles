# If you come from bash you might have to change your $PATH.
export PATH=$HOME/bin:$HOME/.local/bin:/usr/local/bin:$PATH

# Path to your Oh My Zsh installation.
export ZSH="$HOME/.oh-my-zsh"

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time Oh My Zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
ZSH_THEME="robbyrussell"

# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in $ZSH/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment one of the following lines to change the auto-update behavior
# zstyle ':omz:update' mode disabled  # disable automatic updates
# zstyle ':omz:update' mode auto      # update automatically without asking
# zstyle ':omz:update' mode reminder  # just remind me to update when it's time

# Uncomment the following line to change how often to auto-update (in days).
# zstyle ':omz:update' frequency 13

# Uncomment the following line if pasting URLs and other text is messed up.
# DISABLE_MAGIC_FUNCTIONS="true"

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# You can also set it to another string to have that shown instead of the default red dots.
# e.g. COMPLETION_WAITING_DOTS="%F{yellow}waiting...%f"
# Caution: this setting can cause issues with multiline prompts in zsh < 5.7.1 (see #5765)
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
# HIST_STAMPS="mm/dd/yyyy"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Which plugins would you like to load?
# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(
	wp-cli
	git
	zsh-autosuggestions
	zsh-syntax-highlighting
)

[[ -r "$ZSH/oh-my-zsh.sh" ]] && source "$ZSH/oh-my-zsh.sh"

# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='nvim'
# fi

# Compilation flags
# export ARCHFLAGS="-arch $(uname -m)"

# Set personal aliases, overriding those provided by Oh My Zsh libs,
# plugins, and themes. Aliases can be placed here, though Oh My Zsh
# users are encouraged to define aliases within a top-level file in
# the $ZSH_CUSTOM folder, with .zsh extension. Examples:
# - $ZSH_CUSTOM/aliases.zsh
# - $ZSH_CUSTOM/macos.zsh
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"
alias sail='sh $([ -f sail ] && echo sail || echo vendor/bin/sail)'
alias xampp='xampp-manager-launcher.sh'

# opencode (fnm's active version must take precedence)
export PATH="$HOME/.local/share/fnm/aliases/default/bin:$PATH"

# FNM Setup
FNM_PATH="$HOME/.local/share/fnm"
if [[ -x "$FNM_PATH/fnm" ]]; then
  export PATH="$FNM_PATH:$PATH"
  eval "$(fnm env --use-on-cd)"
fi

opencode() {
  if [[ "$PWD" == "$HOME" ]]; then
    (builtin cd -- "$HOME/Projects/general" && command opencode "$@")
    return
  fi

  command opencode "$@"
}

claude() {
  if [[ "$PWD" == "$HOME" ]]; then
    (builtin cd -- "$HOME/Projects/general" && command claude "$@")
    return
  fi

  command claude "$@"
}

# Set up fzf key bindings and fuzzy completion when a line editor is active.
if [[ -o zle && -t 0 && -t 1 ]]; then
  if [[ -r /usr/share/doc/fzf/examples/completion.zsh ]]; then
    source /usr/share/doc/fzf/examples/completion.zsh
    source /usr/share/doc/fzf/examples/key-bindings.zsh
  elif command -v fzf >/dev/null 2>&1; then
    source <(fzf --zsh)
  fi
fi

export EDITOR=nvim

# Claude Desktop's Terminal panel ignores OSC 52, so zellij's mouse-select copy
# never reaches the laptop clipboard; the panel keeps a plain shell instead.
if [[ -z "$ZELLIJ" && -z "$NO_ZELLIJ" && "$TERM_PROGRAM" != "claude-desktop" ]] && command -v zellij >/dev/null 2>&1; then
  # The phone connects over mosh, which leaves SSH_TTY unset but keeps
  # SSH_CONNECTION; its narrow screen needs a borderless, font-safe layout.
  if [[ "$HOST" == "home-dev" && "${SSH_CONNECTION%% *}" == "10.121.16.132" ]]; then
    exec zellij attach --create phone options --default-layout compact --pane-frames false --simplified-ui true
  elif [[ "$HOST" == "home-dev" && -n "$SSH_TTY" ]]; then
    exec zellij attach --create dev
  else
    eval "$(zellij setup --generate-auto-start zsh)"
  fi
fi

export LOCALSITES=~/Local\ Sites

export PROJECTS=~/Projects

# Yazi shell wrapper
function y() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	yazi "$@" --cwd-file="$tmp"
	IFS= read -r -d '' cwd < "$tmp"
	[ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && builtin cd -- "$cwd"
	rm -f -- "$tmp"
}

# Yazi file manager hotkey
[[ -o zle && -t 0 && -t 1 ]] && bindkey -s '^E' 'y\n'

export PATH="$HOME/.cargo/bin:$PATH"
export PATH="$HOME/.revyl/bin:$PATH"

export XDG_CONFIG_HOME="$HOME/.config"

[[ -r "$HOME/.deno/env" ]] && source "$HOME/.deno/env"
export WINEESYNC=1
export WINEFSYNC=1

zellij_tab_name_update() {
  [[ -n $ZELLIJ && -n $ZELLIJ_PANE_ID ]] || return

  local name toplevel prefix
  if toplevel=$(git rev-parse --show-toplevel 2>/dev/null); then
    prefix=$(git rev-parse --show-prefix 2>/dev/null)
    name=${toplevel:t}/$prefix
    name=${name%/}
  elif [[ $PWD == $HOME ]]; then
    name='~'
  else
    name=${PWD:t}
  fi
  [[ -n $name ]] || name=/

  # zellij-tab-state renames this pane's own tab (not the focused one) and
  # keeps any agent-state glyph. Backgrounded to keep cd instant.
  # The one-time reset for a new shell must finish, so it is never cancelled.
  if [[ $1 == new ]]; then
    zellij-tab-state new "$name" >/dev/null 2>&1 &!
    return
  fi
  # A worker from a rapid earlier cd could land last, so cancel it. Check the
  # PID is still that worker first: a disowned job's PID can be reused. The
  # job has its own process group under job control, so this also stops a
  # rename it already started.
  local pid=$_zellij_tab_name_pid
  if [[ -n $pid && -r /proc/$pid/cmdline && $(</proc/$pid/cmdline) == *zellij-tab-state* ]]; then
    { kill -- -$pid || kill $pid } 2>/dev/null
  fi
  zellij-tab-state dir "$name" >/dev/null 2>&1 &!
  _zellij_tab_name_pid=$!
}

typeset -U chpwd_functions
chpwd_functions+=(zellij_tab_name_update)
# A new shell may reuse the pane ID of a closed pane's leftover agent state.
zellij_tab_name_update new

[[ -S /run/docker.sock ]] && export DOCKER_HOST=unix:///run/docker.sock
[[ -d /usr/local/cuda/bin ]] && export PATH="/usr/local/cuda/bin:$PATH"

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

[[ -S "$HOME/.bitwarden-ssh-agent.sock" ]] && export SSH_AUTH_SOCK="$HOME/.bitwarden-ssh-agent.sock"

[[ -f "$HOME/.secrets" ]] && source "$HOME/.secrets"

[[ -x /home/linuxbrew/.linuxbrew/bin/brew ]] && eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv zsh)"

# phpenv
export PHPENV_ROOT="$HOME/.phpenv"
if [[ -x "$PHPENV_ROOT/bin/phpenv" ]]; then
  export PATH="$PHPENV_ROOT/bin:$PATH"
  eval "$(phpenv init -)"
fi

# Zoxide Setup (must be initialized last so its hook sits at the end of the chain)
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init --cmd cd zsh)"

[[ -r "$HOME/.config/profile.d/android-sdk.sh" ]] && source "$HOME/.config/profile.d/android-sdk.sh"
