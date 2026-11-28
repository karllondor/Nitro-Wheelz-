# Nitro Wheelz — two Android release channels (issue #68)

| Channel | App name | Package (never changes) | Source | Installable APK from |
|---|---|---|---|---|
| **QA** | Nitro Wheelz QA | `com.karllondor.nitrowheelz.review.pr45` | branch `qa-channel` | every push to `qa-channel` |
| **STABLE** | Nitro Wheelz | `com.karllondor.nitrowheelz` | branch `main` | an approved tag `v<VERSION>` on `main` only |

Pull requests, pushes to `main` and manual runs build and verify the APK but upload **nothing installable**.
Identities, pinned signer and last delivered versionCodes live in `tools/channels.env`; the logic is `tools/release_channel.py`
(tested by `tools/test_release_channel.py`, run first in every Android CI job).

## Rules enforced by CI (`.github/workflows/android-debug.yml`)
* Only the two package IDs above may appear in the build configuration (`release_channel.py audit`).
* Installable builds need the persistent signing secret `NITRO_DEBUG_KEYSTORE_B64` (no throwaway key); the APK's signer is
  read from the APK and must equal `SIGNING_CERT_SHA256` (`tools/apk_identity.py`).
* versionCode: no build may be below the channel's last delivery; an installable build must be above it.
* A STABLE tag must equal `v` + `VERSION` and point at a commit on `main`.
* QA pushes also run the emulator job on Android 15 (buttons) and Android 16 (gestures): install the last delivered QA APK
  (`QA_PREV_*`) with a custom track and records, install the new build over it, compare the saves byte for byte, then the
  real swipe / BACK checks.

The QA branch is `qa-channel` (`QA_BRANCH` in `tools/channels.env`): a branch named `qa` cannot exist while branches named
`qa/...` exist (e.g. `qa/linux-web-v0143`, PR #35).

## Flow
1. Task branch from `main` → PR into `qa-channel` (build check) → merge into `qa-channel` → QA APK + emulator → owner phone test.
2. After owner PASS: PR `qa-channel` → `main` (merge commit, tree = tested tree). A STABLE APK only after an explicit release tag.
3. After handing an APK to the owner, the next PR raises `QA_LAST_VERSION_CODE` / `QA_PREV_*` (or the STABLE values).

Three statuses are always reported separately: CODE READY · CI / EMULATOR PASS · OWNER PHONE PASS.
Never uninstall either app to "fix" an update: saves (`user://`) live per package.
