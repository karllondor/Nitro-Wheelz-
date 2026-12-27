# Issue #109 · A86 glass v3 (audit fix): one smooth pane per window, cut along a rounded outline

**Audit finding:** wavy panes, ragged glass–pillar boundaries, white streaks in the glass, bad seals.

**Root cause:** the window was chosen by face colour. Reflections painted into the AI texture became
white "paint" faces inside the openings:
- a band across the KITSUNE windscreen,
- ragged white bits along every frame,
- black seal rings around painted wiper arcs.

The pane edge followed the AI mesh's long thin triangles (sawtooth), and only the inner vertices were
projected onto the fitted surface, so the rim stayed wavy. A texture change alone could not fix this.

**Fix** (`tools/car_factory/blender/a86_recipe.py`: `pane_select`, `pane_fields`, `sd_convex`; recipe
key `"pane": true`; method in [docs/car_factory/a86/README.md](../../../../car_factory/a86/README.md)):
1. A quadric is fitted to the window's large dark components.
2. The outline is their convex hull in the quadric frame, inset 4 mm, with 30 mm rounded corners.
3. The full-resolution mesh is iso-cut exactly along that outline, and along a second outline 16 mm
   further out for the black seal.
4. Pane = every face inside the outline that lies on the quadric, whatever its colour or rippled
   normal. The depth tolerance is 25 mm at the edge and grows to 60 mm deep inside the pane, where
   the KAIJU windscreen bulged.
5. Every pane vertex, rim included, is projected onto the quadric.

Silhouettes, paint, lamps, pop-ups, wheels and ride height are unchanged.

## Results

**Triangles:**

| | race view (budget 42 000) | garage (HQ) body |
|---|---:|---:|
| KITSUNE | 41 241 → **38 776** | 143 884 → **136 178** |
| KAIJU | 41 282 → **38 255** | 146 232 → **135 745** |

The flat panes decimate to fewer triangles. **Tests:** `a86_cars_test` and `a86_drive_test`
**PASS** on the rebuilt models.

## Evidence

**Classification on the full-resolution mesh, before → after** (each window drawn flat; cyan =
glass, black = seal):

![classification](a86_kitsune_glass_classification_before_after.jpg)

**Mirror check: the panes rendered as mirrors under strip lights.** A smooth pane reflects smooth
bands; ripples, holes and ragged edges show at once.

| | before | after |
|---|---|---|
| KITSUNE HQ | ![](a86_kitsune_glass_before_hq_mirror.jpg) | ![](a86_kitsune_glass_after_hq_mirror.jpg) |
| KAIJU HQ | ![](a86_kaiju_glass_before_hq_mirror.jpg) | ![](a86_kaiju_glass_after_hq_mirror.jpg) |

**Game glass tint (race body):**

| | before | after |
|---|---|---|
| KITSUNE | ![](a86_kitsune_glass_before_race_tint.jpg) | ![](a86_kitsune_glass_after_race_tint.jpg) |
| KAIJU | not rendered before the fix | ![](a86_kaiju_glass_after_race_tint.jpg) |

**In the game, Godot GL Compatibility** (left before, right after; race car nodes):

![godot](godot_glass_before_after.jpg)

## Remaining

- The parked wipers at the base of each windscreen are the AI model's own geometry, left as is.
- Small painted-in reflections on the body (spoiler lip) remain cosmetic.
