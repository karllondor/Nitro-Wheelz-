#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE 1.0 · scope guard for the R&D phases (#158 Phase A, #159 Phase B, #164 Reference Pack, #160 Academy, #161 Phase D driver).
# Compares the working tree (committed + uncommitted + untracked) with:
#   1. the #158 planning base: only NEW files, only inside the NTI paths (no existing game file,
#      event rule, scoring, save, physics or protected asset is modified, renamed or deleted);
#   2. the Gate A head (Phase B base): the Phase A deliverables (contract code, overlay, lab, tests,
#      golden, Gate A docs) are byte-identical; only the tools/track_intel scripts may change.
#   3. the pinned #164 base (Phase B handoff): the Phase B deliverables are byte-identical too; only the
#      tools/track_intel scripts may change (the Reference Pack adds new files only).
#   tools/track_intel/scope_check.sh            all checks
#   tools/track_intel/scope_check.sh <BASE>     check 1 only, against BASE (the Phase A form)
set -uo pipefail
cd "$(dirname "$0")/../.."
A_BASE="9cc9dd83f65990c1d1f831d803e5e27a95ba9576"
B_BASE="cd4a658021551a4ce3e632619b92f6d27ea5fcb9"
C_BASE="de72c28f17ac3c23860ae1d6f9897b39419b58d6"
ALLOWED='^(game/scripts/track_intel/|game/scenes/labs/(track_zones_lab|event_intel_lab|nti_lab_hub|nti_ref_[a-z_]+)\.tscn$|game/tracks/reference/|game/tests/track_intel/|tools/track_intel/|docs/dev/track_intel/|docs/dev/handoffs/issue-(15[89]|16[014])-|\.github/workflows/nti-(ref-)?lab-apk\.yml$)'
B_MAY_CHANGE='^(tools/track_intel/)'
# Owner-authorized isolated REF 1.2 hooks only; all other shared code stays protected.
REF12_SHARED='^game/scripts/(driving/drive_model|vehicles/car_catalog|vehicles/glb_car|replay/replay_recorder|replay/replay_store|replay/replay_stage)\.gd$'
REF12_BASE="115a59134c9917a499c2da2ab715d00b3d853caf"
bad=0
changes() { git diff --name-status --no-renames "$1" -- ; git ls-files --others --exclude-standard | sed 's/^/A\t/'; }
base1="${1:-$A_BASE}"
while IFS=$'\t' read -r st path rest; do
    [ -z "$st" ] && continue
    if [ "$st" = "M" ] && [[ "$path" =~ $REF12_SHARED ]]; then continue; fi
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
        if [ "$st" != "A" ] && ! [[ "$path" =~ $B_MAY_CHANGE ]] && ! { [ "$st" = "M" ] && [[ "$path" =~ $REF12_SHARED ]]; }; then
            echo "SCOPE FAIL: $st $path (Phase A deliverable changed after Gate A)"; bad2=1
        fi
    done < <(changes "$B_BASE")
    if [ "$bad2" -eq 0 ]; then
        echo "SCOPE PASS: Phase A deliverables unchanged since Gate A ${B_BASE:0:12}; changed: $(git diff --name-only "$B_BASE" -- | grep -E "$B_MAY_CHANGE" | tr '\n' ' ')"
    fi
    bad3=0
    while IFS=$'\t' read -r st path rest; do
        [ -z "$st" ] && continue
        if [ "$st" != "A" ] && ! [[ "$path" =~ $B_MAY_CHANGE ]] && ! { [ "$st" = "M" ] && [[ "$path" =~ $REF12_SHARED ]]; }; then
            echo "SCOPE FAIL: $st $path (Phase A/B deliverable changed after the #164 base)"; bad3=1
        fi
    done < <(changes "$C_BASE")
    if [ "$bad3" -eq 0 ]; then
        echo "SCOPE PASS: Phase A/B deliverables unchanged since the #164 base ${C_BASE:0:12}; changed: $(git diff --name-only "$C_BASE" -- | grep -E "$B_MAY_CHANGE" | tr '\n' ' ')"
    fi
    bad=$((bad | bad2 | bad3))
fi
# REF 1.3 (#164 Owner QA 2026-12-15): the accepted 1.0 / 1.1 track and layout files stay byte-identical
# (old runs keep their geometry); the owner-approved Warsaw IZ3 correction is a NEW file pair in v13/,
# and the 1.4 rounded junction noses (Warsaw, Mondello; #164 owner feedback) are NEW file pairs in v14/.
if ! git diff --quiet --diff-filter=MDRT "$REF12_BASE" -- game/tracks/reference game/assets game/cars; then
    echo "SCOPE FAIL: accepted reference tracks, assets or car profiles changed after REF 1.1"
    bad=1
fi
added="$( { git diff --name-only --diff-filter=A "$REF12_BASE" -- game/tracks/reference game/assets game/cars; git ls-files --others --exclude-standard -- game/tracks/reference game/assets game/cars; } | grep -vE '^game/tracks/reference/v1[34]/ref0[1-7]_[a-z]+_v1[34](\.layout)?\.json$' )"
if [ -n "$added" ]; then
    echo "SCOPE FAIL: new files outside game/tracks/reference/v13/ and v14/: $added"
    bad=1
fi
exit $bad
