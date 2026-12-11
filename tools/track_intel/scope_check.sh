#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE 1.0 · scope guard for the R&D phases (#158 Phase A, #159 Phase B).
# Compares the working tree (committed + uncommitted + untracked) with:
#   1. the #158 planning base: only NEW files, only inside the NTI paths (no existing game file,
#      event rule, scoring, save, physics or protected asset is modified, renamed or deleted);
#   2. the Gate A head (Phase B base): the Phase A deliverables (contract code, overlay, lab, tests,
#      golden, Gate A docs) are byte-identical; only the tools/track_intel scripts may change.
#   tools/track_intel/scope_check.sh            both checks (Phase B)
#   tools/track_intel/scope_check.sh <BASE>     check 1 only, against BASE (the Phase A form)
set -uo pipefail
cd "$(dirname "$0")/../.."
A_BASE="9cc9dd83f65990c1d1f831d803e5e27a95ba9576"
B_BASE="cd4a658021551a4ce3e632619b92f6d27ea5fcb9"
ALLOWED='^(game/scripts/track_intel/|game/scenes/labs/(track_zones_lab|event_intel_lab|nti_lab_hub)\.tscn$|game/tests/track_intel/|tools/track_intel/|docs/dev/track_intel/|docs/dev/handoffs/issue-15[89]-|\.github/workflows/nti-lab-apk\.yml$)'
B_MAY_CHANGE='^(tools/track_intel/)'
bad=0
changes() { git diff --name-status --no-renames "$1" -- ; git ls-files --others --exclude-standard | sed 's/^/A\t/'; }
base1="${1:-$A_BASE}"
while IFS=$'\t' read -r st path rest; do
    [ -z "$st" ] && continue
    if [ "$st" != "A" ]; then echo "SCOPE FAIL: $st $path $rest (NTI changes no existing file)"; bad=1; continue; fi
    if ! [[ "$path" =~ $ALLOWED ]]; then echo "SCOPE FAIL: $path is outside the NTI paths"; bad=1; fi
done < <(changes "$base1")
if [ "$bad" -eq 0 ]; then
    echo "SCOPE PASS: only new files under the NTI paths since ${base1:0:12} ($(git diff --name-only "$base1" | wc -l) tracked + $(git ls-files --others --exclude-standard | wc -l) untracked)"
fi
if [ -z "${1:-}" ]; then
    bad2=0
    while IFS=$'\t' read -r st path rest; do
        [ -z "$st" ] && continue
        if [ "$st" != "A" ] && ! [[ "$path" =~ $B_MAY_CHANGE ]]; then
            echo "SCOPE FAIL: $st $path (Phase A deliverable changed after Gate A)"; bad2=1
        fi
    done < <(changes "$B_BASE")
    if [ "$bad2" -eq 0 ]; then
        echo "SCOPE PASS: Phase A deliverables unchanged since Gate A ${B_BASE:0:12}; changed: $(git diff --name-only "$B_BASE" -- | grep -E "$B_MAY_CHANGE" | tr '\n' ' ')"
    fi
    bad=$((bad | bad2))
fi
exit $bad
