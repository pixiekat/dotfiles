#!/usr/bin/env bash
#
# prune-claude-versions.sh
# ------------------------
# Removes old Claude Code binaries from ~/.local/share/claude/versions,
# keeping ONLY the version the `claude` symlink currently resolves to.
#
# Safe by default: does a dry run unless you pass --really.
#
# @param  --really  Actually delete files (otherwise just shows what would go)
# @return 0 on success, 1 if the active version can't be determined
#

set -euo pipefail

versions_dir="${HOME}/.local/share/claude/versions"
dry_run=true
[[ "${1:-}" == "--really" ]] && dry_run=false

# Work out which binary is live by resolving the launcher symlink
printf "Finding active version.............. "
active="$(readlink -f "${HOME}/.local/bin/claude" 2>/dev/null || true)"
if [[ -z "${active}" || ! -e "${active}" ]]; then
  echo "failed!"
  echo "Couldn't resolve ~/.local/bin/claude, so I'm not touching anything."
  exit 1
fi
echo "$(basename "${active}")"

# Loop over every version and skip the active one
for v in "${versions_dir}"/*; do
  [[ "$(readlink -f "${v}")" == "${active}" ]] && continue
  printf "Removing %-26s " "$(basename "${v}")..."
  if ${dry_run}; then
    echo "skipped (dry run)"
  else
    rm -f -- "${v}" && echo "done!"
  fi
done

${dry_run} && echo "Dry run only. Re-run with --really to delete."
