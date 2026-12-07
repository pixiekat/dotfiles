#!/bin/bash
#######################################################################
# backup-databases.sh
# Dumps every (non-system) MariaDB database to its own .sql file, rolls
# them into one dated .tar.gz, prunes old archives, and optionally
# rsyncs the lot to the Storagebox.
#
# Credentials, in order of preference:
#   1. ~/.my.cnf (the default; nothing secret ever touches the command line)
#   2. --database-user + --database-password VALUE
#   3. --database-user alone (or --database-password with no value):
#      you're asked ONCE, without echo
# For 2 and 3 the password is written to a private (chmod 600) temp
# option file and handed over with --defaults-file, then deleted
# on exit. So it's never in `ps` output for mariadb/mariadb-dump.
# (Heads-up: with option 2 the VALUE is still in THIS script's own
# command line and your shell history. Option 3 avoids both.)
#
# @see https://mariadb.com/kb/en/configuring-mariadb-with-option-files/
# @see https://mariadb.com/kb/en/mariadb-dump/
#
# changelog:
#   - security: password no longer passed as -pSECRET (visible to every
#     user via ps / /proc/*/cmdline while the dump runs).
#   - security: umask 077, so the dumps and the archive are private to
#     you. (Mint's default umask 002 made them readable by anyone.)
#   - fixed: a bare -p made mariadb AND every mariadb-dump prompt, so you
#     typed your password once per database. now you're asked once.
#   - fixed: system-db filter was a substring match, so any db whose name
#     merely CONTAINED "sys" or "mysql" (analysis_db, mysql_app) was
#     silently never backed up. now exact names only.
#   - fixed: a failed login / SHOW DATABASES is now caught, instead of
#     looping once with an empty db name.
#   - changed: one EXIT trap cleans up the temp dir + option file on every
#     exit path, instead of rm -rf copied into each error branch (DRY).
#   - changed: connection args are an array, so paths with spaces are safe.
#   - changed: prefers mariadb / mariadb-dump (mysql* names are deprecated
#     aliases on MariaDB 11+), falling back to the mysql* names.
#######################################################################

# Everything this script creates (temp option file, dumps, archive) is
# readable by you only: 077 masks off all group + other permissions.
umask 077

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --backup-dir)
            BACKUP_DIR="$2"
            shift 2
            ;;
        --date-format)
            DATE_FORMAT="$2"
            shift 2
            ;;
        --database-user)
            DATABASE_USER="$2"
            shift 2
            ;;
        --database-password)
            if [[ -z "$2" || "$2" == --* ]]; then
                # flag passed but no value — treat as empty/prompt
                DATABASE_PASSWORD=""
                shift 1
            else
                DATABASE_PASSWORD="$2"
                shift 2
            fi
            ;;
        --days-to-keep)
            DAYS_TO_KEEP="$2"
            shift 2
            ;;
        --rsync-destination)
            RSYNC_DESTINATION="$2"
            shift 2
            ;;

        --help|-h)
            echo "Usage: $0 [--backup-dir BACKUP_DIR] [--date-format DATE_FORMAT] [--database-user DATABASE_USER] [--database-password DATABASE_PASSWORD] [--days-to-keep DAYS_TO_KEEP] [--rsync-destination RSYNC_DESTINATION]"
            echo "  --backup-dir BACKUP_DIR     Path where backups will be stored (default: $HOME/backup/sql)"
            echo "  --date-format DATE_FORMAT   Date format for backup files (default: %Y%m%d_%H%M%S)"
            echo "  --database-user DATABASE_USER User to connect to MariaDB (default: $USER)"
            echo "  --database-password [PASSWORD] Password for the user. Leave the value off to be"
            echo "                              asked securely (keeps it out of ps and shell history)"
            echo "  --days-to-keep DAYS_TO_KEEP Number of days to keep backups (default: 7)"
            echo "  --rsync-destination RSYNC_DESTINATION Destination for rsyncing backups (default: none)"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

DATABASE_USER="${DATABASE_USER:-}"
#DATABASE_PASSWORD="${DATABASE_PASSWORD:-}"
DATE_FORMAT=${DATE_FORMAT:-%Y%m%d_%H%M%S}
DATE=$(date +"$DATE_FORMAT")
DAYS_TO_KEEP=${DAYS_TO_KEEP:-7}
BACKUP_DIR=${BACKUP_DIR:-$HOME/backup/sql}
RSYNC_DESTINATION=${RSYNC_DESTINATION:-}

# DATABASE_USER is the only "required"; if there's no $HOME/.my.cnf. Fail with message.
if [[ -z "$DATABASE_USER" && ! -f "$HOME/.my.cnf" ]]; then
    echo "Error: No database credentials found. Please either:"
    echo "  - Create $HOME/.my.cnf with your MariaDB credentials, or"
    echo "  - Pass --database-user "
    echo "  - (leave --database-password empty or exclude it to be prompted securely)"
    exit 1
fi

# If $HOME/.my.cnf doesn't exist, just warn and give the user a chance to add it before running for more secure and convenient backups (no password in process list or script)
if [[ ! -f "$HOME/.my.cnf" ]]; then
    echo "Warning: $HOME/.my.cnf not found. Recommended contents:"
    cat <<EOF
[client]
user=$USER
password=yourpassword
socket=/var/run/mysqld/mysqld.sock
EOF
    echo "You can also use --database-user (you'll be asked for the password once, securely)."
    echo "Proceeding anyway..."
fi

# Checks to see if backup directory is writable; if not, exits with an error
if [ -d "$BACKUP_DIR" ]; then
    if [ ! -w "$BACKUP_DIR" ]; then
        echo "Error: Backup directory $BACKUP_DIR is not writable."
        exit 1
    fi
else
    echo "Backup directory $BACKUP_DIR does not exist, creating it."
    mkdir -p "$BACKUP_DIR"
fi

# --- Client binaries ------------------------------------------------------
# MariaDB 11+ prints "Deprecated program name" for the mysql* names, so
# prefer the mariadb* ones and fall back for older installs / MySQL.
DB_CLIENT="$(command -v mariadb || command -v mysql)"
DB_DUMP="$(command -v mariadb-dump || command -v mysqldump)"
if [[ -z "$DB_CLIENT" || -z "$DB_DUMP" ]]; then
    echo "Error: couldn't find mariadb/mysql and mariadb-dump/mysqldump on PATH."
    exit 1
fi

# --- Cleanup on ANY exit ----------------------------------------------------
# One trap instead of rm -rf in every error branch. EXIT fires on normal
# exit, on `exit 1`, and when the script dies, so nothing sensitive is
# left lying around. ${VAR:+...} only expands if VAR is set, so an early
# exit (before these exist) doesn't try to delete "".
TMP_DIR=""
CRED_FILE=""
cleanup() {
    [[ -n "$TMP_DIR" ]] && rm -rf -- "$TMP_DIR"
    [[ -n "$CRED_FILE" ]] && rm -f -- "$CRED_FILE"
}
trap cleanup EXIT

# --- Connection args ----------------------------------------------------------
# An ARRAY, not a string: each element stays one argument even if it has
# spaces in it, and "${CONN_ARGS[@]}" expands them all correctly quoted.
#
# NOTE: --defaults-file / --defaults-extra-file must be the FIRST option
# on the command line, or the client ignores it. Hence it goes in first.
CONN_ARGS=()

if [[ -z "$DATABASE_USER" && -f "$HOME/.my.cnf" ]]; then
    # 1. The happy path: ~/.my.cnf holds everything.
    CONN_ARGS+=(--defaults-file="$HOME/.my.cnf")
else
    # 2/3. User from the flag. Get the password if we don't have one:
    #   [[ -v VAR ]] = "was it set at all?" (flag given, even if empty)
    if [[ ! -v DATABASE_PASSWORD || -z "$DATABASE_PASSWORD" ]]; then
        # No terminal (cron, systemd timer) = nobody to ask. Refuse
        # instead of hanging forever on a prompt no one will see.
        if [[ ! -t 0 ]]; then
            echo "Error: need a password but there's no terminal to ask on."
            echo "  Use ~/.my.cnf for unattended runs."
            exit 1
        fi
        # -s = silent (no echo), -r = keep backslashes literal
        read -rsp "MariaDB password for $DATABASE_USER: " DATABASE_PASSWORD
        echo
    fi

    # Write a private option file. mktemp creates it as 600 already, and
    # umask 077 above backs that up. printf, not echo: echo can mangle
    # passwords starting with - or containing backslashes.
    #
    # Option-file quoting: wrap in "..." and escape \ and " inside, so a
    # password with spaces, #, or quotes is read back exactly.
    CRED_FILE="$(mktemp)" || { echo "Error: couldn't create temp option file."; exit 1; }
    escaped_pw="${DATABASE_PASSWORD//\\/\\\\}"
    escaped_pw="${escaped_pw//\"/\\\"}"
    printf '[client]\nuser="%s"\npassword="%s"\n' "$DATABASE_USER" "$escaped_pw" > "$CRED_FILE"
    unset escaped_pw DATABASE_PASSWORD   # drop the plaintext from memory ASAP

    # --defaults-file (read ONLY this file), not --defaults-extra-file:
    # the "extra" file is read BEFORE ~/.my.cnf, so a .my.cnf user/password
    # would quietly override the ones you just gave on the command line.
    CONN_ARGS+=(--defaults-file="$CRED_FILE")
fi

CONN_ARGS+=(--socket=/var/run/mysqld/mysqld.sock)

# --- Which databases? -----------------------------------------------------------
# -N = no column-name header row ("Database"), -B = plain batch output,
# one name per line. We grab the list FIRST and check it worked, rather
# than piping straight into grep (a pipe hides the client's failure).
if ! db_list="$("$DB_CLIENT" "${CONN_ARGS[@]}" -N -B -e "SHOW DATABASES;")"; then
    echo "Error: couldn't list databases (bad credentials or server down?)."
    exit 1
fi

# Drop the system schemas. -x = the WHOLE line must match, so only those
# exact names go, not every db that happens to contain "sys" or "mysql".
# (grep exits 1 when nothing's left, so || true stops that counting as failure.)
ALL_DBS="$(grep -vxE 'information_schema|performance_schema|sys|mysql' <<< "$db_list" || true)"

if [[ -z "$ALL_DBS" ]]; then
    echo "No user databases found; nothing to back up."
    exit 0
fi

# Create tmp directory for individual dumps (removed by the EXIT trap)
TMP_DIR=$(mktemp -d "$BACKUP_DIR/tmp_dbs_XXXXXX") || exit 1

# Dump each database individually
while IFS= read -r DB; do
    echo "Dumping database: $DB"
    "$DB_DUMP" "${CONN_ARGS[@]}" "$DB" > "$TMP_DIR/${DB}_$DATE.sql" || {
        echo "Error: dump failed for $DB!"
        exit 1      # the trap tidies TMP_DIR + CRED_FILE
    }
done <<< "$ALL_DBS"

# Archive all individual dumps into a single tar.gz in the backup directory.
# `-C dir .` = "cd into dir, archive everything there": no `ls *.sql` in a
# subshell to word-split, and it can't break on odd file names.
ARCHIVE="$BACKUP_DIR/all-dbs_$DATE.tar.gz"
tar -czf "$ARCHIVE" -C "$TMP_DIR" . || {
    echo "Error: tar failed!"
    exit 1
}

# Done with the loose .sql files; clear TMP_DIR now rather than at exit.
rm -rf -- "$TMP_DIR"
TMP_DIR=""

# Clean up local backups older than $DAYS_TO_KEEP days
find "$BACKUP_DIR" -name "*.tar.gz" -mtime +"$DAYS_TO_KEEP" -delete

if [[ -n "$RSYNC_DESTINATION" ]]; then
    rsync -avz -e "ssh -p 23" "$ARCHIVE" "$RSYNC_DESTINATION/" || {
        echo "Error: rsync failed!"
        exit 1
    }

    rsync -avz --delete -e "ssh -p 23" "$BACKUP_DIR/" "$RSYNC_DESTINATION/" || {
        echo "Error: rsync cleanup failed!"
        exit 1
    }
fi


