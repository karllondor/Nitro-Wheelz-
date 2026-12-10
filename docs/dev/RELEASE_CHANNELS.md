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

## Controlled LAB delivery (Owner approved 2026-12-09)

LAB is an **on-demand, experimental delivery route**, not a third permanent release identity. QA and STABLE remain the only two permanent channels; their current automatic publication, signer, versionCode and save-migration gates are unchanged. Ordinary PR and manual build checks still do not automatically publish installable APKs.

- Use LAB only when the Owner explicitly requests or authorizes a playable experiment/device diagnostic. Each LAB has a clear label, source commit and distinct `com.karllondor.nitrowheelz.lab.<scope>` package ID. A LAB must not overwrite QA/STABLE, silently change their package or signer, advance their versionCode, or be promoted to an official release. Keep LAB versionCode monotonic within its own package when updating. Use the authorized signing configuration and verify the actual certificate; never expose credentials or signing secrets.
- Deliver the actual signed APK through an owner-accessible GitHub LAB Release asset (preferred for durable direct APK download, explicitly labeled prerelease/experimental) or a retained, explicitly scoped Actions LAB artifact. Do not attach APK binaries to normal Git history. Preserve the original bytes and record the artifact expiry if applicable. Private Drive is an authorized fallback if GitHub delivery is unavailable or inappropriate for the file. Verify the owner can access the destination; do not weaken repository or file permissions just to make a link work.
- A successful export, a PR check, a SHA recorded in a report, a temporary runner path, or an originating Codex/Claude task attachment alone is **not** delivery. Before handoff, verify the actual uploaded file or trusted provider digest, package, app label, version/versionCode, source SHA, signer fingerprint, byte size, SHA-256 and real download URL. Report what was verified and the exact artifact/release identifier. Give brief install/use instructions. Keep originals until the upload receipt is verified.
- If the upload route is unavailable, report `DELIVERY_BLOCKED` with exact staged filename/path, size, SHA-256 (if readable) and the access/upload blocker. Recover an existing binary first; obtain owner authorization before rebuilding a missing binary. A newly exported binary may have a different hash: report new vs original, never imply byte identity without verification. If an export-only CI route is needed, scope it to the requested LAB, review its permissions and identity checks, and preserve both permanent channel gates. This policy is not itself an implementation of a new CI workflow.
- Track `CODE_READY`, `CI_PASS`, `APK_DELIVERED`, and `OWNER_PHONE_PASS` independently. No experimental or diagnostic APK is a production PASS. Use `NOT_REQUIRED` for tasks not requesting an installer. No silent official version bumps, full-suite reruns just for uploading, or extra builds when an existing verified APK can be reused.

Every normal task handoff requiring a playable Android build must follow this rule; see `AGENTS.md` and `docs/dev/HANDOFF_TEMPLATE.md`. The same delivery receipt applies to an explicitly authorized signed QA integration candidate. Any exception to the QA/STABLE publishing mechanism must be reviewed separately; this documentation does not authorize bypassing it.
