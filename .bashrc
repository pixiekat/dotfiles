# ~/.bashrc: executed by bash(1) for non-login shells.
# see /usr/share/doc/bash/examples/startup-files (in the package bash-doc)
# for examples

# If not running interactively, don't do anything
case $- in
    *i*) ;;
      *) return;;
esac

# Shared bash+zsh helpers (_has, service_exists). Loaded FIRST, because
# ~/.aliases and ~/.functions below (and the oh-my-posh check) use them.
if [ -f "$HOME/.config/shell/helpers.sh" ]; then
    . "$HOME/.config/shell/helpers.sh"
else
    # Graceful fallback (link not made yet on this box): warn once, and
    # define slower-but-correct stand-ins so every check still works.
    echo "bashrc: ~/.config/shell/helpers.sh missing -- run pixiekat-dotfiles-link" >&2
    _has() { [ -x "$(command -v -- "$1" 2>/dev/null)" ]; }
    service_exists() { systemctl cat -- "$1.service" >/dev/null 2>&1; }
fi

# don't put duplicate lines or lines starting with space in the history.
# See bash(1) for more options
HISTCONTROL=ignoreboth

# append to the history file, don't overwrite it
shopt -s histappend

# for setting history length see HISTSIZE and HISTFILESIZE in bash(1)
HISTSIZE=1000
HISTFILESIZE=2000

# check the window size after each command and, if necessary,
# update the values of LINES and COLUMNS.
shopt -s checkwinsize

# If set, the pattern "**" used in a Wpathname expansion context will
# match all files and zero or more directories and subdirectories.
#shopt -s globstar

# make less more friendly for non-text input files, see lesspipe(1)
[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"

# set variable identifying the chroot you work in (used in the prompt below)
if [ -z "${debian_chroot:-}" ] && [ -r /etc/debian_chroot ]; then
    debian_chroot=$(cat /etc/debian_chroot)
fi

# set a fancy prompt (non-color, unless we know we "want" color)
case "$TERM" in
    xterm-color|*-256color) color_prompt=yes;;
esac

# uncomment for a colored prompt, if the terminal has the capability; turned
# off by default to not distract the user: the focus in a terminal window
# should be on the output of commands, not on the prompt
#force_color_prompt=yes

if [ -n "$force_color_prompt" ]; then
    if [ -x /usr/bin/tput ] && tput setaf 1 >&/dev/null; then
  # We have color support; assume it's compliant with Ecma-48
  # (ISO/IEC-6429). (Lack of such support is extremely rare, and such
  # a case would tend to support setf rather than setaf.)
  color_prompt=yes
    else
  color_prompt=
    fi
fi

if [ "$color_prompt" = yes ]; then
    PS1='${debian_chroot:+($debian_chroot)}\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '
else
    PS1='${debian_chroot:+($debian_chroot)}\u@\h:\w\$ '
fi
unset color_prompt force_color_prompt

# If this is an xterm set the title to user@host:dir
case "$TERM" in
xterm*|rxvt*)
    PS1="\[\e]0;${debian_chroot:+($debian_chroot)}\u@\h: \w\a\]$PS1"
    ;;
*)
    ;;
esac

# enable color support of ls and also add handy aliases
if [ -x /usr/bin/dircolors ]; then
    test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"
    alias ls='ls --color=auto'
    #alias dir='dir --color=auto'
    #alias vdir='vdir --color=auto'

    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
fi

# colored GCC warnings and errors
#export GCC_COLORS='error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

# some more ls aliases
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'

# Add an "alert" alias for long running commands.  Use like so:
#   sleep 10; alert
alias alert='notify-send --urgency=low -i "$([ $? = 0 ] && echo terminal || echo error)" "$(history|tail -n1|sed -e '\''s/^\s*[0-9]\+\s*//;s/[;&|]\s*alert$//'\'')"'

# Source aliases file if it exists
if [ -f ~/.aliases ]; then
    . ~/.aliases
fi

# Source private aliases (machine-local / not committed to the public repo)
if [ -f ~/.aliases_private ]; then
    . ~/.aliases_private
fi

# Special alias to reload .bashrc
alias reload-bash='source ~/.bashrc'

# Source functions file if it exists
if [ -f ~/.functions ]; then
    . ~/.functions
fi

# Source private functions (machine-local / not committed to the public repo)
if [ -f ~/.functions_private ]; then
    . ~/.functions_private
fi

# if oh-my-posh is installed, initialise it
if _has oh-my-posh; then
    case "$(hostname)" in
    "debian-8gb-hel1-1")
        theme_name="1_shell"
        ;;
    "naelaedra")
        theme_name="velvet"
        ;;
    "tyrande")
        theme_name="neko"
        ;;
    *)
        theme_name="M365Princess"
        ;;
    esac
    eval "$(oh-my-posh init bash --config ~/.cache/oh-my-posh/themes/${theme_name}.omp.json)"
fi

# Cargo/Rust env. Needed here as well as in ~/.profile because a
# NON-login bash (most terminal tabs) never reads ~/.profile.
# Guarded: it used to error on every box without Rust installed.
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
