# Executed by login shells. Shell agnostic - no bash or zsh specific syntax.
# Sourced by ~/.zprofile for zsh login shells.

# add usr/bin, usr/local/bin, usr/sbin, and /opt/homebrew/bin to PATH if they exist
for dir in /usr/bin /usr/local/bin /usr/sbin /opt/homebrew/bin; do
    if [ -d "$dir" ]; then
        PATH="$dir:$PATH"
    fi
done

# if running bash
if [ -n "$BASH_VERSION" ]; then
    # include .bashrc if it exists
    if [ -f "$HOME/.bashrc" ]; then
	. "$HOME/.bashrc"
    fi
fi

# Add user's private bin directories to PATH if they exist
if [ -d "$HOME/bin" ]; then
    PATH="$HOME/bin:$PATH"
fi

#######################################################################
# DOTFILES_DIR / DOTFILES_PRIVATE_DIR -- where the dotfiles repos live.
#
# The ONE place that decides it, exported so every shell, function and
# script can just use "$DOTFILES_DIR" instead of re-deciding (the
# path used to be typed out in five different files).
#
# The rule: a dev box (has ~/webdev/projects) keeps them under
# ~/webdev/projects/codeberg/pixiekat/; a server keeps them in ~.
# Set either variable yourself beforehand to override.
#
# Set even if the folder doesn't exist yet, because
# pixiekat-dotfiles-init uses it as the place to clone INTO.
#
# @see pixiekat-dotfiles-* in ~/.functions
#######################################################################
if [ -d "$HOME/webdev/projects" ]; then
    _dotfiles_base="$HOME/webdev/projects/codeberg/pixiekat"
else
    _dotfiles_base="$HOME"
fi
DOTFILES_DIR="${DOTFILES_DIR:-$_dotfiles_base/dotfiles}"
DOTFILES_PRIVATE_DIR="${DOTFILES_PRIVATE_DIR:-$_dotfiles_base/dotfiles-private}"
export DOTFILES_DIR DOTFILES_PRIVATE_DIR
unset _dotfiles_base

if [ -d "$DOTFILES_DIR/bin" ]; then
    PATH="$DOTFILES_DIR/bin:$PATH"
fi

if [ -d "$HOME/.local/bin" ]; then
    PATH="$HOME/.local/bin:$PATH"
fi

if [ -d "$HOME/.cargo/bin" ]; then
    PATH="$HOME/.cargo/bin:$PATH"
fi

if [ -d "$HOME/.config/composer/vendor/bin" ]; then
    PATH="$HOME/.config/composer/vendor/bin:$PATH"
fi

if [ -d "$HOME/.symfony5/bin" ]; then
    PATH="$HOME/.symfony5/bin:$PATH"
fi

if [ -d "$HOME/.yarn/bin" ]; then
    PATH="$HOME/.yarn/bin:$PATH"
fi

# Rust/Cargo environment
if [ -f "$HOME/.cargo/env" ]; then
    . "$HOME/.cargo/env"
fi

# Deno environment
if [ -f "$HOME/.deno/env" ]; then
    . "$HOME/.deno/env"
fi

if [ -d "$HOME/.config/symfony-cli/bin" ]; then
    PATH="$HOME/.config/symfony-cli/bin:$PATH"
fi

#######################################################################
# NVM, the fast way: put the DEFAULT node on PATH without loading nvm.
#
# Loading nvm.sh normally runs `nvm use default`, which was ~0.95s of a
# ~1.05s zsh startup (measured with zprof). But all `nvm use` really does
# for a new shell is put one folder on PATH. nvm's aliases are plain text
# files, so we can follow them ourselves in a few microseconds:
#
#   alias/default      -> "lts/*"
#   alias/lts/*        -> "lts/krypton"
#   alias/lts/krypton  -> "v24.14.0"
#   => PATH += $NVM_DIR/versions/node/v24.14.0/bin
#
# node, npm, npx and your global npm tools work straight away. The real
# nvm is loaded the first time you type `nvm` (see the nvm() stand-in in
# ~/.functions).
#
# POSIX sh only (no [[ ]], no arrays): dash reads this at graphical
# login, which is also why GUI-launched apps (VS Code) now see node.
#
# @see https://github.com/nvm-sh/nvm#manual-install
#######################################################################
if [ -d "$HOME/.nvm" ]; then
    export NVM_DIR="$HOME/.nvm"

    # Follow the alias chain, max 5 hops (a loop guard, in case two
    # aliases ever point at each other).
    _nvm_v="default"
    _nvm_hops=0
    while [ -f "$NVM_DIR/alias/$_nvm_v" ] && [ "$_nvm_hops" -lt 5 ]; do
        read -r _nvm_v < "$NVM_DIR/alias/$_nvm_v"
        _nvm_hops=$((_nvm_hops + 1))
    done

    # Turn what's left into a folder. ${_nvm_v#v} strips a leading "v".
    #   "24.14.0" -> exact match
    #   "24" / "24.14" -> newest installed version that starts with it
    #   "node", "stable", or nothing matched -> newest installed overall
    _nvm_v="${_nvm_v#v}"
    _nvm_bin=""
    case "$_nvm_v" in
        *.*.*) [ -d "$NVM_DIR/versions/node/v$_nvm_v/bin" ] && _nvm_bin="$NVM_DIR/versions/node/v$_nvm_v/bin" ;;
        [0-9]*) _nvm_bin="$(ls -d "$NVM_DIR/versions/node/v$_nvm_v".* 2>/dev/null | sort -V | tail -n 1)/bin" ;;
    esac
    if [ ! -d "$_nvm_bin" ]; then
        _nvm_bin="$(ls -d "$NVM_DIR"/versions/node/v* 2>/dev/null | sort -V | tail -n 1)/bin"
    fi

    # Only if it really exists (a box with nvm but no node installed yet)
    [ -d "$_nvm_bin" ] && PATH="$_nvm_bin:$PATH"

    # Tidy up: these were scratch variables, don't leave them in the shell.
    unset _nvm_v _nvm_hops _nvm_bin
fi

# Add bash-games to PATH, if they exist.
if [ -d "$HOME/webdev/projects/codeberg/pixiekat/bash-games" ]; then
    PATH="$HOME/webdev/projects/codeberg/pixiekat/bash-games:$PATH"
fi

# Shell-agnostic aliases and functions, sourced from one place so both shells
# inherit them (zsh pulls this via `source ~/.profile` in .zshrc; bash reaches
# its own copies via .bashrc).
#
# Guarded to INTERACTIVE shells only ($- contains 'i'). Two reasons:
#   1. aliases/functions are meaningless non-interactively, so there's nothing
#      to gain from loading them in a script or one-shot.
#   2. it keeps a non-interactive /bin/sh -- e.g. the display manager sourcing
#      ~/.profile at graphical login -- from parsing bash/zsh-only syntax such
#      as hyphenated function names (pixiekat-*), which dash rejects outright.
# Interactive zsh/bash accept that syntax fine, so our names stay ergonomic.
#
# Also skipped when:
#   - in BASH: near the top of this file, bash already sourced ~/.bashrc,
#     which loads all four of these itself. Loading them here too meant
#     every login bash read them twice.
#   - _PROFILE_ENV_ONLY is set: ~/.zprofile wants PATH early but leaves
#     the aliases for ~/.zshrc to load after Oh My Zsh.
# So in practice this block runs for zsh, via `source ~/.profile` in .zshrc.
case "$-" in
  *i*)
    if [ -z "$BASH_VERSION" ] && [ -z "$_PROFILE_ENV_ONLY" ]; then
      [ -f "$HOME/.aliases" ]           && . "$HOME/.aliases"
      [ -f "$HOME/.functions" ]         && . "$HOME/.functions"
      [ -f "$HOME/.aliases_private" ]   && . "$HOME/.aliases_private"
      [ -f "$HOME/.functions_private" ] && . "$HOME/.functions_private"
    fi
    ;;
esac
