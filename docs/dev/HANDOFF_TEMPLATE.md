# Nitro Wheelz — per-task handoff template

File name: `docs/dev/handoffs/issue-<number>-YYYYMMDD-<agent>.md`

```text
ISSUE / CLAIM / OWNER:
MODEL / TOOL VERSIONS:
BASE BRANCH + SHA:
WORK BRANCH + HEAD SHA:
OTHER OPEN PRs REVIEWED:
PATHS TOUCHED / PATHS NOT TOUCHED:
WHY THIS FIX / USER EVIDENCE:
IMPLEMENTATION + EXACT FILE/FUNCTION:
TESTS: PASS / FAIL / NOT RUN
ANDROID / WEB / DESKTOP DEVICE PROOF:
APP VERSION / ARTIFACT LINK:
REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED:
WHAT REMAINS / WHY:
NEXT SAFE ACTION FOR THE NEXT AGENT:
```

Do not reuse a prior handoff filename; each agent writes a new evidence snapshot in its isolated PR. Do not overwrite or delete earlier handoffs. The GitHub issue tracks task status and phone acceptance; `WORK_STATE.json` is only a snapshot.

## Dev Log content handoff — every normal task

Read the current published `main:docs/content-lab/MEDIA_WORKFLOW.md` (v2.2 or later) and `drive-config.json` at task start/resume and final handoff, including when this branch contains older copies. Use a connector/read-only fetch without disturbing the working checkout. No separate content trigger is required for future tasks.

```text
WORKFLOW_REF: canonical workflow URL + exact commit actually read
CONTENT_PLAN: goal, before/attempt/after, intended capture and source version; write before changes
CONTENT_STATUS: READY_FOR_EDIT / CAPTURE_PENDING / WAITING_FOR_UPLOADER / VERIFYING / BLOCKED / NO_MEDIA_NEEDED
STORY: unique Git path/link to public-safe STORY.md
MANIFEST: unique Git path/link to manifest.json
DRIVE: verified private package/file IDs and links, or staged package + accessible transfer route
BRAKI: exact missing shot/access/verification, next action; concrete reason for NO_MEDIA_NEEDED
```

Preserve meaningful process evidence. Full images, video, audio and masters stay at their highest available original quality on private Drive; Git keeps stories, manifests/indexes and permitted small previews. Verify actual upload before `READY_FOR_EDIT`; preserve staging until receipt. Record content status separately from code readiness, physical-device tests and release. The manual seven-task pilot uses `main:docs/content-lab/BACKFILL_TRIGGER.md`; it is not a recurring task-start requirement.


## Content quality 2.2

Follow [CONTENT_QUALITY.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/CONTENT_QUALITY.md). Delivery and technical verification do not certify driving or editorial quality.

SOURCE_QUALITY: APPROVED / REJECTED / REVIEW_REQUIRED
QUALITY_REVIEW: report link + actual reviewer/method + source SHA-256 + permitted in/out
QUALITY_BLOCKERS: precise failure and required recapture; preserve rejected QA evidence
FINAL_QUALITY (episode only): exact export SHA-256 + full playback/audio review + final gate result

Missing review or active hold blocks editing/publishing at its respective stage; normal game QA remains separate.

## Android APK / LAB delivery (when requested)

Read the current canonical `main:docs/dev/RELEASE_CHANNELS.md` and preserve the separate QA/STABLE gates. A successful build is not an upload receipt.

```text
APK_DELIVERY: DELIVERED / DELIVERY_BLOCKED / NOT_REQUIRED
DELIVERY_ROUTE: GitHub LAB Release asset / Actions artifact / authorized private Drive / QA channel
DOWNLOAD_URL + ARTIFACT/RELEASE ID + EXPIRY (if applicable): actual verified destination
SOURCE_SHA / APP_LABEL / PACKAGE / VERSION / VERSION_CODE:
APK_FILENAME / BYTE_SIZE / SHA256 / SIGNER_CERT_SHA256:
VERIFICATION: actual bytes/provider digest, identity, access; original vs rebuilt if relevant
INSTALL / FEATURE ACCESS INSTRUCTIONS:
DELIVERY_BLOCKER / STAGED_PATH / NEXT ACTION:
OWNER_PHONE_PASS: PASS / FAIL / NOT RUN
```

Keep original bytes until delivery is verified. Record explicit blockers rather than a task-only attachment link. Do not rebuild a missing APK without authorization. Do not advance official QA/STABLE versionCodes for LAB-only deliveries.
