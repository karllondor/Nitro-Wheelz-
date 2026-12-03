# Owner QA audit and acceptance register
Baseline ce52eaf731a85e5511ee482bdd9322af03cee2d7, physical Android screenshots from 2026-12-03. No new runtime tests performed in preparing this reference.

## Confirmed code evidence
| ID | Finding | Source (v0.1.65) | Corrective task |
|---|---|---|---|
| A01 | Rounded face applied only in selected nav/portrait callsites; editor theme overrides slope to 0 | nw_ui.gd:100–121; nw_nav_button.gd:28–39; nw_theme.gd:232–301; creative/workspace.gd:53–64 | 01 |
| A02 | FOCUS/BUTTON_FOCUS equals SELECTION; boot grabs first focus; Terrain Builder explicitly primary | nw_tokens.gd:37–41; boot.gd:324–338,995–996 | 01 |
| A03 | Legacy generated icons and separate SVG sets mixed; one registry needed | ui_icons.gd; menu_icons/; developer/; tools/ | 01 |
| F01 | Graphics HFlow wraps; selected button gets check; width grows with text | nw_graphics_settings.gd:58–70 | 01 |
| F02 | Expand-fill hero stage pushes menu lower | boot.gd:441–490 | 02A |
| E04 | TRACK action caption overwritten with redundant track name; fallback RANDOM TRACK for unknown paths | boot.gd:1143–1158,1188–1260 | 02A |
| E01 | Custom gesture scroll, focus-follow, integer scroll, inspector rebuild on focus | touch_scroll.gd:25–107; boot.gd:745–765 | 02A: reproduce, root cause not confirmed |
| E02/E03 | Slanted image clipping even in rectangular inspector; custom tracks no cached image | boot.gd:802–847,850–884; nw_data.gd:165–169 | 02A |
| D01–D03 | Separate editor headers/toolbar layouts, inconsistent row spacing, terrain setup/build title unchanged | terrain_builder.gd:410–521; track_editor.gd:248–342; track_builder.gd:178–240 | 02A |
| D04 | Tile builder only creates a new saved file; no visible open/save-as/rename/redo | track_builder.gd:223–245,518–530; undo_stack implementation | 02A |
| B01 | Combined retaining walls/bridges/cliff mesh disables casting | terrain_world.gd:943–989; render_quality.gd:49–58 | 02B |
| B02 | Concrete shoulder condition is urban-only, not bridge segment based | drift_track.gd:89–97,340–346 | 02B |
| B03 | Venue mesh (paddock, start/finish structures/lights) explicitly OFF; roadside vegetation/stones/rocks OFF | terrain_scenery.gd:734–756,887–888,1042–1045,1658–1669 | 02B |
| C01 | Digital meter 0.50 wide / 0.134 high, paint geometry depends on width | hud_style.gd:267; race_hud.gd:274–291 | 02B |
| C02 | BANKED SCORE label and micro event_cue drawn in portrait | race_hud.gd:315–369 | 02B |

## Owner physical observations versus unverified claims
- Owner reported substantially improved Follow/Chase shadows, minor acceptable Top Down imperfections, lowest noticed about 34 FPS versus prior observed 16–18 FPS. Not a matched benchmark. Protect current performance.
- Marked bridge shadow strip and apparent detached vehicle silhouette suggest missing bridge caster; code supports the hypothesis, exact scene root cause must still be reproduced. Do not enable all road casting, remove legitimate terrain projections or claim fixed based on code alone.
- Owner confirmed Android system BACK works on their handset. API35/API36 prior Home exit prompt failure and stale fixture remain separate evidence; don't rewrite navigation blindly or mark emulator PASS.
- Nine screen families plus Settings feedback are owner evidence. Screens not physically reviewed require coverage; record all controls and actual captured frames.
- Proposed Tile Builder name and 512×288 thumbnail size are working recommendations, not new owner-approved engine capabilities. No promise of successful custom preview capture until measured.

## Priority and acceptance
P0: A01/A02 one design contract across all buttons; no focus/selection confusion. P1: icons, HUD, bridge/venue casts and concrete materials, menu/editor/track list fixes. P2: thumbnail generation with cached fallback, measured independently. Task 04 integrates one QA candidate after exact-head green CI and owner authorization. No production or stable release. Preserve all v0.1.65 improvements, identity, saves and protected assets.
