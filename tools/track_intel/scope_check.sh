#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): Phase A must only ADD files inside its own paths.
# Compares the working tree (committed + uncommitted + untracked) with the planning base.
#   tools/track_intel/scope_check.sh [BASE]   (default: the #158 planning commit)
set -uo pipefail
cd "$(dirname "$0")/../.."
BASE="${1:-9cc9dd83f65990c1d1f831d803e5e27a95ba9576}"
ALLOWED='^(game/scripts/track_intel/|game/scenes/labs/track_zones_lab\.tscn$|game/tests/track_intel/|tools/track_intel/|docs/dev/track_intel/|docs/dev/handoffs/issue-158-)'
bad=0
while IFS=$'\t' read -r st path rest; do
    [ -z "$st" ] && continue
    if [ "$st" != "A" ]; then echo "SCOPE FAIL: $st $path $rest (Phase A changes no existing file)"; bad=1; continue; fi
    if ! [[ "$path" =~ $ALLOWED ]]; then echo "SCOPE FAIL: $path is outside the #158 paths"; bad=1; fi
done < <(git diff --name-status --no-renames "$BASE" -- ; git ls-files --others --exclude-standard | sed 's/^/A\t/')
if [ "$bad" -eq 0 ]; then
    echo "SCOPE PASS: only new files under the #158 paths since ${BASE:0:12} ($(git diff --name-only "$BASE" | wc -l) tracked + $(git ls-files --others --exclude-standard | wc -l) untracked)"
fi
exit $bad
