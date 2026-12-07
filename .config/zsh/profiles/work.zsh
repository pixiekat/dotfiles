# vs code aliases, if code exists

# first check if we have code-insiders and alias it to code, if code doesn't exist.
if _has code-insiders && ! _has code; then
    alias code='code-insiders'
fi

# check to see if code is executable or if it's alised (in the case of code-insiders) before adding the rest of the aliases
if which code &>/dev/null || which code-insiders &>/dev/null; then
    export EDITOR='code'
    alias code-remote='code --remote ssh-remote+pixiekat'

    # open current directory in code
    alias open-in-vscode='code $(pwd) 2>/dev/null &'
fi

# sublime text aliases, if subl exists
if _has subl; then
    alias open-in-sublime='subl $(pwd) 2>/dev/null &'
fi

# Git Cola aliases
if _has flatpak; then
    # Is the git-cola flatpak installed? Every installed flatpak app gets a
    # launcher in an "exports/bin" folder (system-wide or per-user), so a
    # quick file test answers it -- no `flatpak list` run on every new
    # terminal. (-e follows the launcher symlink, so a half-removed app
    # with a dangling launcher doesn't count.)
    if [ -e /var/lib/flatpak/exports/bin/com.github.git_cola.git-cola ] \
        || [ -e "$HOME/.local/share/flatpak/exports/bin/com.github.git_cola.git-cola" ]; then
        alias git-cola='flatpak run com.github.git_cola.git-cola cola 2>/dev/null'
        alias open-in-git-cola='flatpak run com.github.git_cola.git-cola cola --repo "$(pwd)" 2>/dev/null &'
    fi

    # get list of all installed flatpaks.
    # deprecated, use flatpak-list-installed
    alias list-flatpaks='flatpak list --app'
    alias flatpak-list-installed='flatpak list --app'

    # get outdated flatpaks
    alias flatpak-outdated='flatpak remote-ls --updates'
else
    # if flatpak doesn't exist, check if git-cola exists and add alias
    if _has git-cola; then
        alias git-cola='git-cola 2>/dev/null'
        alias open-in-git-cola='git-cola --repo "$(pwd)" 2>/dev/null &'
    fi
fi

if _has php; then
    alias pixiekat-switch-php='sudo update-alternatives --config php'
fi

###
# composerNN / acliNN -- run composer or Acquia CLI under a specific PHP.
#
#   composer83 install    = php8.3 /path/to/composer install
#   acli84 ...            = php8.4 /path/to/acli ...
#
# One loop instead of four copy-pasted blocks (DRY): to support a new PHP
# version, add it to the list. An alias is only made if that phpX.Y is
# installed AND composer/acli are.
#
# ${commands[x]} is zsh's own lookup table of programs on PATH: the full
# path, instantly, with no subshell (this file is zsh-only, so that's fine).
# It also replaces the hard-coded /usr/local/bin/composer and /usr/bin/phpX.Y,
# which broke on any box that installed them somewhere else.
# ${v//./} turns "8.3" into "83" for the alias name.
#
# changelog:
#   - changed: loop instead of 4 copies; paths looked up, not hard-coded.
###
for _php_v in 8.2 8.3 8.4 8.5; do
    _has "php$_php_v" || continue
    if _has composer; then
        alias "composer${_php_v//./}=php$_php_v ${commands[composer]}"
    fi
    if _has acli; then
        alias "acli${_php_v//./}=php$_php_v ${commands[acli]}"
    fi
done
unset _php_v

# does docker exist?
if _has docker; then
    # ollama aliases: always defined when docker is here. They used to ask
    # `docker ps` at startup whether an ollama container existed, which
    # costs a daemon round-trip on EVERY new terminal, and can hang the
    # prompt when the docker daemon is stopped. Now, if there's no ollama
    # container, running the alias just tells you so:
    #   "Error response from daemon: No such container: ollama"
    alias ollama-ls='docker exec -it ollama ollama ls'
    alias ollama-run='docker exec -it ollama ollama run'

    ###
    # Docker stacks for work (Konsole "Katherine" profile)
    #
    # Each line becomes <name>-up, -down, -update, -status, -tail-logs,
    # -ups-and-downs, -bash, -open-folder, -edit-compose... plus
    # `pixiekat-dc all <action>`. Shared machinery lives in ~/.functions;
    # personal.zsh has the home list. Missing folders are skipped quietly.
    #
    # Format:  <name>  <folder under ~/webdev/projects/docker>  [alt folders]
    ###
    PIXIEKAT_DC_TABLE="${PIXIEKAT_DC_TABLE}
mailpit  mailpit
ollama   ollama
"

    alias pixiekat-docker-ps='docker ps'
    alias pixiekat-docker-compose-dev="docker compose -f docker-compose.yml -f docker-compose.dev.yml"
    alias pixiekat-dcdev='pixiekat-docker-compose-dev'
fi

###
# start-/stop-/status-/restart- apache & php
#
#   restart-apache, start-php, status-php, stop-apache ...
#
# Which PHP-FPM? PIXIEKAT_PHP_FPM_VERSION, default 8.3. Override it per
# box (e.g. in ~/.zshenv or before this loads) when a server runs another:
#     export PIXIEKAT_PHP_FPM_VERSION=8.4
#
# NOTE: restart-* does a systemctl RELOAD (graceful: finishes in-flight
# requests and re-reads config, without dropping connections), as before.
# Use `sudo systemctl restart <unit>` when you really need a hard restart.
#
# `for a b in ...` is zsh: it takes the list two words at a time, so each
# pass gets a short name AND its systemd unit.
# service_exists skips a service this box doesn't have, so no aliases that
# can only fail. (They used to be defined everywhere, unconditionally.)
#
# changelog:
#   - changed: one loop instead of 8 aliases; PHP version is a variable
#     instead of "php8.3-fpm" typed four times.
#   - changed: only defined where the service exists.
###
PIXIEKAT_PHP_FPM_VERSION="${PIXIEKAT_PHP_FPM_VERSION:-8.3}"
for _svc_short _svc_unit in apache apache2 php "php${PIXIEKAT_PHP_FPM_VERSION}-fpm"; do
    service_exists "$_svc_unit" || continue
    alias "start-$_svc_short=sudo systemctl start $_svc_unit"
    alias "stop-$_svc_short=sudo systemctl stop $_svc_unit"
    alias "status-$_svc_short=sudo systemctl status $_svc_unit"
    alias "restart-$_svc_short=sudo systemctl reload $_svc_unit"
done
unset _svc_short _svc_unit

# this should exist but we still want to check
if [ -f /etc/hosts ]; then
    alias pixiekat-edit-hosts='sudo nano /etc/hosts'
fi

# if dnf or yum exists and apt does not, alias to apt for memory reasons.
if _has dnf && ! _has apt; then
    alias apt='sudo dnf'
elif _has yum && ! _has apt; then
    alias apt='sudo yum'
fi

# ------------------------------------------------------------------
# launch-delinea: SSH into the Delinea jump host and run "launch <id>"
#
# Usage:   launch-delinea 11326
#
# $1 = the first argument passed to the function (the target ID)
# ------------------------------------------------------------------
launch-delinea() {
    # Guard clause: bail out with a friendly message if no ID was given.
    # -z tests whether a string is empty. >&2 sends the message to stderr.
    if [[ -z "$1" ]]; then
        echo "usage: launch-delinea <id>" >&2
        return 1   # non-zero = failure, so scripts/&& chains know it failed
    fi

    # optional arguments for request-tty y|n and log-level-quiet y|n
    # defaults are n and y, respectively. If you want to request a tty but not quiet the log, use "y n".
    if [[ -n "$2" ]]; then
        local request_tty="$2"
    else
        local request_tty="n"
    fi

    if [[ -n "$3" ]]; then
        local log_level_quiet="$3"
    else
        local log_level_quiet="y"
    fi

    # delinea is found in ~/.ssh/config.d/work; see dotfiles-private/.ssh/config.d/work for details.
    local args=()
    if [[ "$request_tty" == "y" ]]; then
        args+=("-t")  # request a pseudo-tty so we can see the output
    fi
    if [[ "$log_level_quiet" == "y" ]]; then
        args+=("-q") # quiet mode, suppresses most warnings
    fi
    ssh "${args[@]}" delinea "launch $1"
}

# --- ModSecurity audit log helpers ------------------------------------------
if [ -f "/var/log/apache2/modsec/modsec_audit.log" ]; then
    _MODSEC_AUDIT_LOG="/var/log/apache2/modsec/modsec_audit.log"
elif [ -f "/var/log/apache2/modsec_audit.log" ]; then
    _MODSEC_AUDIT_LOG="/var/log/apache2/modsec_audit.log"
else
    _MODSEC_AUDIT_LOG=""
fi
#_MODSEC_AUDIT_LOG="/var/log/apache2/modsec/modsec_audit.log"

# Only define these on machines that actually have the audit log.
if [[ -f "$_MODSEC_AUDIT_LOG" ]]; then

    # Internal helper: print every complete audit entry for one client IP,
    # across the current log AND rotated copies (.1, .2.gz, ...).
    # zcat -f decompresses .gz files and passes plain files through unchanged.
    # Rotated files are read oldest-first, so output stays in time order.
    _modsec-entries-for-ip() {
        # List old- and new-location logs, oldest first.
        # awk '!seen[$0]++' drops repeats while keeping order, because on
        # servers still using the old path, both globs match the SAME files.
        sudo bash -c 'zcat -f $(ls -1tr /var/log/apache2/modsec_audit.log* '"$_MODSEC_AUDIT_LOG"'* 2>/dev/null | awk '"'"'!seen[$0]++'"'"')' \
        | awk -v ip="$1" '
            /^--[0-9a-f]+-A--$/ { keep = 0; expect_a = 1; boundary = $0; next }
            expect_a            { expect_a = 0; if ($4 == ip) { keep = 1; print boundary } }
            keep                { print }
        '
    }

    # What did a given IP request?
    modsec-requests-by-ip() {
        local ip="$1"
        if [[ -z "$ip" ]]; then
            echo "usage: modsec-requests-by-ip <ip>" >&2
            return 1
        fi
        # Request lines look like "GET /path HTTP/2.0". Matching any
        # uppercase method keeps PATCH, CONNECT, PROPFIND, etc. too.
        _modsec-entries-for-ip "$ip" | grep -E '^[A-Z]+ [^ ]+ HTTP/[0-9.]+$'
    }

    # Which rules did a given IP trip, most frequent first?
    modsec-rules-by-ip() {
        local ip="$1"
        if [[ -z "$ip" ]]; then
            echo "usage: modsec-rules-by-ip <ip>" >&2
            return 1
        fi
        # Rule IDs appear in the H section as [id "920210"].
        # \K drops the [id " prefix so only the number is printed.
        _modsec-entries-for-ip "$ip" | grep '^Message:' | grep -oP '\[id "\K\d+' | sort | uniq -c | sort -rn
    }
fi
