# Owner rendering evidence: v0.1.63, 1 December 2026

This bundle publishes the owner's previously supplied QA images for the rendering workers. It contains **eight Nitro Wheelz screenshots, one external Drift It reference screenshot and one existing video contact sheet**. It contains **no gameplay video**.

These are observations from **v0.1.63**, based on QA commit `a3ff84149e0383101ad64260f8218088cb9bc43a`. They are not physical-device acceptance evidence for PR #83 or the subsequent 01C/01D changes.

[Provenance and hashes](manifest.json) · [Image checksums](SHA256SUMS) · [Original owner report on its separate documentation branch](https://github.com/karllondor/Nitro-Wheelz-/blob/docs/v0163-owner-qa-rendering/docs/dev/owner-qa/v0.1.63-rendering-2026-12-01.md)

## Included screenshots

The files retain the exact **received WebP attachment bytes**, with no further encoding, resizing, sharpening or other image processing. The earlier chat labels ended in `.jpg`; the received files are WebP. Original handset JPEG bytes are not available in this batch and are not claimed here.

The descriptions below reproduce the existing owner QA record. They are not a new hardware test.

| Original chat label | Included file | Recorded view |
| --- | --- | --- |
| `1000078530.jpg` | [1000078530.webp](1000078530.webp) | Touge, top-down; environmental shadow at kerb |
| `1000078528.jpg` | [1000078528.webp](1000078528.webp) | Touge, top-down; verge/asphalt/kerb boundary |
| `1000078527.jpg` | [1000078527.webp](1000078527.webp) | Touge; car on pink zone |
| `1000078526.jpg` | [1000078526.webp](1000078526.webp) | Touge; car shadow and tyre marks |
| `1000078524.jpg` | [1000078524.webp](1000078524.webp) | Fuji Speedway Short; chase beside kerb |
| `1000078523.jpg` | [1000078523.webp](1000078523.webp) | Fuji; top-down and stepped vehicle shadow |
| `1000078533.jpg`, subsequently `image-1.webp` | [1000078533.webp](1000078533.webp) | Touge; environmental shadow at kerb |
| `1000078531.jpg` | [1000078531.webp](1000078531.webp) | Touge; shadow across paint and asphalt |
| Brave browser screenshot, `2026-12-01-07-05-14-779` | [Drift It reference](driftit-candy-cane-pass-reference.webp) | Candy Cane Pass; external visual comparison only |

The owner described the first four images as ULTRA, the next three as legacy SOFT and the last two as HIGH. The available batch contains eight Nitro stills, a Drift It still and a separate recording, so the **exact profile assignment to individual files is unresolved**. Do not infer profile, time of day, tree-shadow setting or rendering resolution from a filename.

The reported problems include visibly stepped vehicle shadows, stripe-like artefacts on asphalt and apparent discontinuities where shadows cross blue/white kerbs. These observations guide controlled reproduction; they do not prove any particular root cause.

The Drift It screenshot is a reference for comparison only. It is not a Nitro Wheelz implementation, asset source, benchmark or proof about the other game's renderer.

## Contact sheet and original recording

[Existing video contact sheet](1000078529-contact-sheet.png) is included unchanged from the previously received PNG attachment. It is a derived overview of the recording, not the original video and not evidence of continuous motion review.

![Existing contact sheet from the owner's recording](1000078529-contact-sheet.png)

The original recording is available through the owner's authorized ChatGPT attachment:

[Original HEVC recording, 1000078529.mp4](https://chatgpt.com/library?file_id=libfile_27f9af66340881918e7b343e256c1e0d&account_id=personal)

- Original byte count: **366,672,080**.
- Original SHA-256: `8eb2bc7d4560be0e41fd256aa7958493e1c781edcabcf40b5c162dc6bf61ccb0`.
- This link requires the owner's authorized ChatGPT session. A GitHub checkout or an external worker may not be able to open it.
- The original video is **not uploaded in this bundle**.
- A locally prepared H.264 viewing derivative, `1000078529-review.mp4` (73,841,926 bytes), is also **not uploaded in this bundle**. No download link to an absent repository file is provided.

If the original recording cannot be accessed, report motion validation as NOT RUN and use the included stills/contact sheet only for the conclusions they support.

## Reproduction use

For 01C, compare vehicle, barrier, tree and kerb shadow edges at fixed camera pose and light, then measure shadow stability during actual camera/car motion. For 01D, inspect car edges, fine road texture, paint and distant scenery at the same output resolution. Keep scene and quality settings recorded for each new capture.

Any on-screen FPS values in these historical screenshots are isolated observations, not a controlled cross-profile GPU benchmark. Keep software-rendered results separate from hardware measurements.

The 01B software reproduction and remaining device limits are documented separately in [its handoff](../../../handoffs/v0164-task01b-shadow-receivers.md). The images here predate that candidate.

## Verification and scope

`manifest.json` lists exactly the ten included image files, their source attachment identifiers, byte counts, SHA-256 digests and Git blob SHA-1 values. From this directory:

```sh
sha256sum -c SHA256SUMS
```

The source preparation checkout has an unpublished local commit `d4155b2e4106d6a5d5ddbe832ade50f31164c7fe`. That SHA is provenance only and is not a claimed remote evidence commit. Use this bundle's actual published commit when pinning evidence.

All files are outside `game/`. This is an evidence publication, not a new game build or a change to approved runtime assets.
