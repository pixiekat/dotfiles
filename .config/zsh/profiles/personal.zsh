# (shared.zsh, which only held service_exists, is gone: that now lives in
# ~/.config/shell/helpers.sh, loaded by .zshrc before any profile.)

# hyfetch, if exists, aliases
if _has hyfetch; then
    alias blahajfetch='hyfetch -p transgender'
    alias hy-effable-husbands='hyfetch -p nonbinary'
    alias ineffable-husbands='hy-effable-husbands'
    alias hyclexa='hyfetch -p bisexual'
    alias clexa-forever='hyclexa'
    alias team-free-will='hyfetch -p queer'
    alias destiel-will-never-die='hyfetch -p omnisexual'
    alias baby-its-klaine-outside='hyfetch -p rainbow'
fi

###
# Jellyfin aliases & functions
###
if _has jellyfin; then

    # ── Database backup ─────────────────────────────────────────────
    # Usage: jellyfin-backup-db [label]
    #   jellyfin-backup-db              -> jellyfin-db-20261006-1432.db
    #   jellyfin-backup-db GOOD-511eps  -> jellyfin-db-GOOD-511eps-20261006-1432.db
    #
    # Uses sqlite3's .backup command, which takes a consistent snapshot
    # even while Jellyfin is running (it understands WAL; plain cp doesn't).
    # Needs: sudo apt install sqlite3
    if [ -d /mnt/storage/katy ]; then
        # Where Jellyfin DB backups live; change it here and everything follows
        typeset -g JELLYFIN_BACKUP_DIR="/mnt/storage/katy"

        jellyfin-backup-db() {
            local db="/var/lib/jellyfin/data/jellyfin.db"
            local stamp="$(date +%Y%m%d-%H%M)"

            # ${1:+$1-} means: "if $1 is set and non-empty, insert '$1-', else nothing"
            local dest="$JELLYFIN_BACKUP_DIR/jellyfin-db-${1:+$1-}${stamp}.db"

            sudo sqlite3 "$db" ".backup '$dest'" \
                && echo "Backed up to $dest" \
                || echo "Backup failed :(" >&2
        }

        # just open up the backup folder
        alias jellyfin-open-backups='xdg-open /mnt/storage/katy'

        # List backups, newest first, with human-readable sizes
        alias jellyfin-list-backups='ls -lht "$JELLYFIN_BACKUP_DIR"/jellyfin-db-*.db'
    fi

    # ── Logs ────────────────────────────────────────────────────────
    if [ -d /var/log/jellyfin ]; then
        # what to filter out of the logs when using `jellyfin-logs-no-refresh`
        typeset -g JELLYFIN_LOG_NOISE='xmltv|refresh'

        # Open the logs folder in your file manager (Dolphin, on KDE)
        alias jellyfin-open-logs='xdg-open /var/log/jellyfin'

        ###
        # _jellyfin_newest_log -- print the path of the newest Jellyfin log.
        #
        # Shared by the three aliases below (DRY: the `ls -t | head` used
        # to be typed out in each). Jellyfin starts a new dated log file
        # every day, so "newest" = today's.
        #
        # (N) is a zsh glob qualifier: "if nothing matches, give me
        # nothing" instead of the "no matches found" error, so an empty
        # log folder gets a friendly message.
        #
        # @return 0 and the path on stdout; 1 if there are no logs
        ###
        _jellyfin_newest_log() {
            local -a logs
            logs=(/var/log/jellyfin/*.log(N.om))   # om = newest first
            if (( ${#logs} == 0 )); then
                echo "No Jellyfin logs in /var/log/jellyfin... nothing to show" >&2
                return 1
            fi
            print -r -- "${logs[1]}"
        }

        # Follow the newest log; -F keeps following across rotation
        alias jellyfin-tail-logs='tail -F "$(_jellyfin_newest_log)"'

        # Just get the most recent log file and the latest lines with less but no following
        alias jellyfin-less-logs='less "$(_jellyfin_newest_log)"'

        # Follow the newest log with the noise (xmltv refreshes, etc.) filtered out.
        #
        # --line-buffered: grep normally saves up its output in big chunks
        # when it's writing into a pipe or file, so lines could show up late.
        # This makes it pass each line on as soon as it arrives.
        #
        # changelog:
        #   - fixed: it piped `less` into grep, which (less isn't interactive
        #     in a pipe) printed the log once and stopped. The comment said
        #     "follow", so it now really follows, like jellyfin-tail-logs.
        alias jellyfin-logs-no-refresh='tail -F "$(_jellyfin_newest_log)" | grep --line-buffered -viE "$JELLYFIN_LOG_NOISE"'
    fi

    # ── Service control ─────────────────────────────────────────────
    if service_exists jellyfin; then
        alias jellyfin-start='sudo systemctl start jellyfin'
        alias jellyfin-stop='sudo systemctl stop jellyfin'
        alias jellyfin-restart='sudo systemctl restart jellyfin'
        alias jellyfin-status='systemctl status jellyfin'   # read-only, no sudo needed

        # Bonus: systemd's own view (startup crashes show up here
        # even when Jellyfin dies before writing its own log)
        alias jellyfin-journal='journalctl -u jellyfin -f'
    fi

fi

###
# Docker stacks for home (Konsole "Katy" profile)
#
# Each line below becomes a set of commands: <name>-up, -down, -update,
# -status, -tail-logs, -ups-and-downs, -bash, -open-folder, -edit-compose...
# plus `pixiekat-dc all <action>` across all of them. The machinery is
# shared in ~/.functions (so work.zsh can have its own list); this is just
# the list. A stack whose folder isn't on this box is skipped quietly.
#
# Format:  <name>  <folder under ~/webdev/projects/docker>  [alt folders]
#
# (ErsatzTV's commands keep their old names: ersatztv-tail-logs,
# ersatztv-ups-and-downs, ersatztv-bash, ersatztv-open-folder,
# ersatztv-edit-compose. They used to be hand-written here.)
###
PIXIEKAT_DC_TABLE="${PIXIEKAT_DC_TABLE}
archivebox   archivebox
epg          epg
ersatztv     ersatztv
weatherstar  weatherstar
rustdesk     rustdesk-server rustdesk
"
# rustdesk: the folder is rustdesk-server/ on tyrande, rustdesk/ on naelaedra

# Note: package-manager judgement moved to default.zsh so every profile
# (work included >:3) gets roasted, not just this one.
