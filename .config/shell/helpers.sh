#######################################################################
# ~/.config/shell/helpers.sh -- tiny shared helpers for bash AND zsh.
#
# Sourced FIRST by both shells (top of ~/.zshrc and ~/.bashrc), before
# the zsh profiles, ~/.aliases and ~/.functions, so every one of those
# can use these. Keep it small, fast, and free of side effects: only
# function definitions live here, nothing runs on load.
#
# Why a separate file? zsh loads .config/zsh/profiles/*.zsh BEFORE
# ~/.aliases, so anything both need had to be copy-pasted into both
# (service_exists was). One file, loaded first, fixes that (DRY).
#
# Not read by /bin/sh (dash), so bash/zsh-isms are allowed, but every
# function must work in BOTH shells.
#
# @see ~/.zshrc, ~/.bashrc (where it's sourced)
#######################################################################

# Include-once guard: `return` in a sourced file stops just this file.
[ -n "$_PIXIEKAT_HELPERS_LOADED" ] && return 0
_PIXIEKAT_HELPERS_LOADED=1

#######################################################################
# _has -- is <command> installed as a real program on $PATH?
#
# usage: if _has docker; then ...; fi
#
# The fast replacement for  [ -x "$(command -v foo)" ] . That old idiom
# is correct, but $( ) starts a SUBSHELL (a forked copy of your shell)
# every time; dozens of them on every new terminal add up. These are
# shell BUILTINS, so nothing is forked:
#   zsh:  whence -p   = path lookup only
#   bash: type -P     = path lookup only
#
# "Path lookup only" matters: plain `command -v foo` also says yes to
# an ALIAS or FUNCTION called foo. e.g. work.zsh aliases apt='sudo dnf'
# on Fedora boxes, and we don't want that to count as "apt is installed".
#
# @param  $1  command name
# @return 0 if an executable by that name is on $PATH, else 1
#######################################################################
_has() {
    if [ -n "$ZSH_VERSION" ]; then
        whence -p -- "$1" >/dev/null 2>&1
    elif [ -n "$BASH_VERSION" ]; then
        type -P -- "$1" >/dev/null 2>&1
    else
        # some other shell: fall back to the portable (forking) idiom
        [ -x "$(command -v -- "$1" 2>/dev/null)" ]
    fi
}

#######################################################################
# service_exists -- does a systemd service called <name> exist?
#
# usage: if service_exists jellyfin; then ...; fi
#
# Checks for the unit FILE in systemd's standard folders, instead of
# asking systemctl. Two wins:
#   1. no forks, so it's instant at shell startup.
#   2. it's right about stopped + disabled services. The old version
#      used `systemctl list-units --all`, which only lists units systemd
#      has LOADED; a disabled, stopped jellyfin wasn't listed, so the
#      jellyfin-start alias vanished exactly when you needed it.
#
# Folders, highest priority first: admin overrides, runtime units,
# then package-installed units (Debian/Mint use /lib, others /usr/lib).
#
# @param  $1  service name, without ".service"
# @return 0 if a unit file exists, else 1
# @see    man systemd.unit ("Unit File Load Path")
#
# changelog:
#   - moved here from .aliases + .config/zsh/profiles/shared.zsh (it was
#     defined in both).
#   - changed: unit-file check instead of systemctl list-units (above).
#######################################################################
service_exists() {
    local dir
    for dir in /etc/systemd/system /run/systemd/system /lib/systemd/system /usr/lib/systemd/system; do
        [ -e "$dir/$1.service" ] && return 0
    done
    return 1
}
