# v0.1.67 Task 03B · Final owner UI corrections

[Draft PR #121](https://github.com/karllondor/Nitro-Wheelz-/pull/121) · [Updated screenshot gallery](v0167-task03b/gallery.md)

| Revision | SHA or ref |
| --- | --- |
| Previous PR head | `e9448f9853a66f3db17fa0536b1800c1aa8a39f3` |
| Task 03B implementation | `d02ee4b54175f2a77685b8e4fde665c7ce942b0d` |
| Working branch | `fix/v0167-owner-ui-polish` |
| Draft target | `integration/v0167-cinematic-environment-qa` |

The request specified GPT-6.2 Sol / High. Codex did not expose the deployed variant or effort. Validation used pinned Godot 4.7.2 stable `ed1daf0bf`.

## UI changes

- Home displays the saved name and earned star count next to the circular avatar. The compact name ellipsizes when the safe-area width runs out. Developer has a rounded-square face at 78% of its former width, a Home-specific SVG code glyph, and its full square touch target.
- The shared editor header paints Back and Help at 83% of their former diameter and raises both by exactly three layout units. The same layout unit scales the position and target with the viewport. Both buttons retain their full square touch targets. Titles, track names, tool rows and dock spacing use the existing layout.
- Node Editor now listens to viewport size changes so switching landscape resolutions recomputes the controls even when the logical canvas size stays the same.
- Results keeps the centered announcement above the board and car. WATCH REPLAY still uses the optional playback callback. [Results regression and capture](v0167-task03b/gallery.md)
- The existing Garage proposal inherits the same header changes. The production file remains under the #109 claim. The proposal check validates both creative workspaces across the same viewport matrix. [Garage patch](v0167-task03/garage-creative-workspaces.patch) · [Proposal check](v0167-task03/check-garage-proposal.gd) · [File claim](https://github.com/karllondor/Nitro-Wheelz-/issues/109#issuecomment-7429473316)

## Verification

| Check | Result |
| --- | --- |
| Pinned Godot import, Python foundation and protected-art comparison | PASS |
| Home routes, visible profile data, long names and Developer target geometry | PASS |
| Portrait touches on the invisible Back and Help edges, controller focus and system Back | PASS |
| Editor navigation, dirty-track protection, tile history, Node editing, Terrain gestures and file round trips | PASS |
| Exact editor offsets, five safe-area sizes, and Livery/Tuning proposal geometry and routes | PASS |
| Results announcement bounds, independent replay and restart callbacks, editor return | PASS |
| Native Linux Compatibility screenshots at 960 × 540, 1280 × 720 and 1920 × 1080 | PASS |
| Android-style portrait layout at 360 × 800 and 390 × 844 | PASS with simulated system insets |
| Android handset, Android emulator and physical gamepad | NOT RUN |

The 1280 × 720 desktop editor targets measure 48 × 48 pixels and the painted circles measure about 40 pixels across. At 360 × 800 the targets measure 44 × 44 pixels and the circles measure about 37 pixels across. Some native capture runs report the pre-existing Godot cleanup warning after saving the frames. [Test and capture excerpts](v0167-task03b/verification.txt)
