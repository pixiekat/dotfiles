# default.zsh -- shared baseline sourced by EVERY profile (work, katy, and the
# unknown-profile fallback) before the profile-specific fragment layers on top.
# Put things here that every world should get. Zsh-only: this file is sourced
# from .zshrc, never from .profile/.bashrc, so zsh builtins like `print` are fine.

# Package manager judgement (corrected for Red Hat crimes).
# Lives here rather than in personal.zsh so the work profile gets judged too. >:3
if _has apt; then
    # apt = Debian family; sub-sort by the exact distro via /etc/os-release.
    # Sourcing it in $(...) runs in a subshell, so ID (and NAME/VERSION/etc.)
    # never leak into the real shell environment.
    distro_id=$(. /etc/os-release 2>/dev/null && echo "$ID")
    case "$distro_id" in
        linuxmint)  print -u2 "mint? cinnamon toast crunch. good puppygirl!" ;;
        ubuntu)     print -u2 "ubuntu. snaps and all, bless. still love you." ;;
        pop)        print -u2 "pop!_os? System76 gang. tasteful." ;;
        debian|*)   print -u2 "debian? good puppygirl!" ;;   # plain Debian + anything unlabeled
    esac
else
    # not-debian fallbacks
    if _has nix-env || _has nix; then
        print -u2 "NixOS. you've ascended. or lost your mind. possibly both."
    elif _has port; then
        print -u2 "macports?? oh you're a PURIST temu unix user. respect, kind of."
    elif _has brew; then
        print -u2 "apple tax on temu unix in this economy?"
    elif _has yum; then
        print -u2 "Oh god what is wrong with you?"
    elif _has dnf; then
        print -u2 "Oh god what is wrong with you? (but make it newer)"
    elif _has pacman; then
        print -u2 "btw i use arch (you didn't even have to tell me)"
    elif _has zypper; then
        print -u2 "openSUSE? bold choice. respect."
    elif _has apk; then
        print -u2 "Alpine. minimalist. i see you."
    elif [ "$(uname)" = "Darwin" ]; then
        print -u2 "darwin detected. condolences re: the dock."
    elif _has emerge; then
        print -u2 "...you compile everything? sir/madam/friend, your CPU is tired."
    elif grep -qi microsoft /proc/version 2>/dev/null; then
        print -u2 "WSL? linux in a windows trenchcoat. we see you."
    fi
fi

###
# Trash aliases
#
# TRASH_DIR follows the freedesktop.org Trash spec: $XDG_DATA_HOME/Trash,
# which is ~/.local/share/Trash unless you've moved XDG_DATA_HOME. Inside:
#   files/  the trashed things themselves
#   info/   one .trashinfo per item (where it came from, and when)
#
# @see https://specifications.freedesktop.org/trash-spec/latest/
#
# changelog:
#   - changed: TRASH_DIR used "/home/$USER/...", which is wrong for root
#     (/root) or any home outside /home; now XDG_DATA_HOME, else $HOME.
#   - fixed: trash-empty's fallback was `rm -rf $TRASH_DIR/*` in DOUBLE
#     quotes, so the path was baked in unquoted when the alias was made.
#     In zsh an empty trash also made `*` fail ("no matches found"), and
#     `*` skips dotfiles. It now empties files/ and info/ by removing and
#     recreating them, all paths quoted, and only after a y/N.
###
typeset -g TRASH_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"
if _has gio; then
    alias trash-empty="gio trash --empty"
    alias trash-picking="gio trash --list"
elif [ -d "$TRASH_DIR" ]; then
    # read -q: zsh's one-key y/N prompt; true only for y/Y.
    # `function name {` (not `name() {`) so that if a trash-empty ALIAS
    # already exists, zsh can't alias-expand the name mid-definition.
    function trash-empty {
        if read -q "REPLY?Empty the trash in $TRASH_DIR? This cannot be undone. (y/N) "; then
            echo
            rm -rf -- "$TRASH_DIR/files" "$TRASH_DIR/info" \
                && mkdir -p -- "$TRASH_DIR/files" "$TRASH_DIR/info" \
                && echo "Emptying the trash........... done!"
        else
            echo
            echo "Trash left alone... skipping"
            return 1
        fi
    }
    alias trash-picking='find "$TRASH_DIR/files" -mindepth 1'
fi

# ── bin-it <file>... ────────────────────────────────────────────────
# Move files to the trash instead of deleting them.
# Tries, in order: gio (GNOME/KDE-friendly), trash-put (trash-cli),
# then a plain mv into $TRASH_DIR as a last resort.
# (rm is still there if you really mean it.)
bin-it() {
    # No arguments? Show usage instead of doing something odd.
    if (( $# == 0 )); then
        echo "Usage: bin-it <file>..." >&2
        return 1
    fi

    if _has gio; then
        gio trash -- "$@"
    elif _has trash-put; then
        trash-put -- "$@"
    elif [ -d "$TRASH_DIR/files" ]; then
        # -n = never overwrite something already in the trash.
        # Note: this path doesn't record the original location.
        mv -n -- "$@" "$TRASH_DIR/files/"
    else
        echo "No trash method found. Nothing was moved." >&2
        return 1
    fi

    # $? is the exit status of whichever branch ran above.
    if (( $? == 0 )); then
        echo "Moved $* to trash. Use 'trash-empty' to empty it, or 'trash-picking' to see what's in it."
    else
        echo "Something went wrong; check the files above :(" >&2
        return 1
    fi
}
