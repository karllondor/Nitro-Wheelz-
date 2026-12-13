# Nitro Wheelz — visual recovery comparison

**Status: experimental, CPU checks PASS; native visual review and Android NOT RUN.**

Base: QA70 `fbde76f4fc6caa185086f651c07773963959dcf7`. Engine: Godot 4.7.2.

The owner supplied a winter drifting reference and requested a substantial visual improvement. This small comparison isolates two specific limitations found in the current source. It is a stationary, scripted visual fixture, not a playable drift mode or a completed graphics fix. It adds no production entry point and writes no garage settings.

## Findings that motivate the test

1. `assets/shaders/winter/pavement.gdshader` leaves vertex positions unchanged. The A120 relief function in `snow_pages.gdshaderinc` affects colour and normal shading. It cannot create a raised blanket, occluding bank silhouette or geometric parallax. The persistent snow state and 4 cm optical contours are useful and are reused here.
2. `assets/shaders/nitro_car_body.gdshader` adds camera-space studio highlights and an artificial horizon through `EMISSION`. These can contribute to a look disconnected from outdoor lighting. The optional material candidate uses ordinary scene lighting and sky reflections while retaining the body textures, paint masks and lamp controls. Whether it looks better remains untested.

## Run the comparison

From the repository root, with a working native display:

```bash
godot --path game --rendering-method gl_compatibility --audio-driver Dummy \
  --resolution 1280x720 res://labs/visual_recovery/visual_recovery.tscn
```

Alternatively open `game/project.godot`, open this scene, and use **Run Current Scene** (F6). Do not replace the game's main scene.

| Control | Treatment |
| --- | --- |
| 1 | Current QA70-style snow shading and original body material |
| 2 | Raised snow blanket and channels, original body material |
| 3 | Flat snow shading, candidate scene-lit body material |
| 4 | Geometric snow and candidate body material |
| C | Rear three-quarter, low snow-detail, front car-detail camera |
| T | Golden light / daylight |
| Esc | Exit this process |

The car mesh, colour, pose, snow state and camera remain identical when switching treatments. This scene's lighting and staging are a controlled fixture, not a reconstructed screenshot of the full QA70 game. The original glass and wheel shaders are retained, so mode 3 is specifically a body-material comparison.

## Capture real evidence

Choose a fresh absolute output directory:

```bash
godot --path game --rendering-method gl_compatibility --audio-driver Dummy \
  --resolution 1280x720 --script res://labs/visual_recovery/check_and_capture.gd \
  -- --capture-dir /absolute/path/to/new-captures
```

This produces eight matched PNGs and a JSON manifest with the actual engine, renderer, output dimensions, image SHA-256, car asset, camera and fixture state. Image generation is not used. A saved image is labelled `REVIEW_REQUIRED`, not visually approved. Review the actual pictures before describing the candidate as better.

The capture path deliberately rejects a headless display with exit code 2. A dummy renderer cannot supply valid visual evidence.

## CPU verification

```bash
godot --headless --path game --script res://labs/visual_recovery/check_and_capture.gd \
  -- --validate-only
python3 tools/check_project.py --base-ref fbde76f4fc6caa185086f651c07773963959dcf7
```

The fixture creates one 12 × 12 m mesh with 4 cm cells: **90,601 vertices / 180,000 triangles**. It applies 576 scripted wheel stamps to the existing QA70 map. Toggling geometry changes a shader uniform, not the mesh topology or stored snow bytes. The canonical physical base depth remains 55 mm; the experiment's visible blanket is 120 mm.

This is a deliberately dense bounded proof, **not a demonstrated mobile performance budget**. A constant mesh avoids this fixture's CPU remeshing, but GPU vertex sampling, texture upload, shadows and fill rate still require measurement.

## Acceptance before expansion

- Compare low-angle A/B for smooth walls, rounded shoulders and actual occlusion.
- Inspect the same change in daylight and golden light; reject clipped white snow or excessive blue tint.
- Compare body highlights while changing camera angle; verify shape, paint colour and material separation.
- Match real wheel sockets and tyre dimensions before contact-quality acceptance. This fixture uses a documented generic 2.4 m wheelbase / 1.5 m track.
- Confirm existing state handles repeated/crossing tracks. The unchanged optical-profile regression already passes, but new surface crossings still need rendered review.
- Measure the actual Android scene and full-game integration separately. No FPS or thermal claim follows from these CPU checks.
- Only after the visible result is worthwhile, design prebuilt or reusable road patches and qualify hills, bridges, tunnels, patch boundaries, camera movement, replay and LAN.

Do not reintroduce the archived B/C synchronous road clipping/remeshing unchanged. Do not rewrite the snow physics, change the default renderer, import another car collection, or integrate this scene into QA/STABLE as part of this proof.

## Known material integration constraint

`car_lamps.gd` identifies the production body shader by identity and retains material references. A future production implementation must explicitly handle that contract. This stationary lab does not create the lamp controller; it only compares body material response with lamp levels at their defaults. Retaining lamp uniforms is not runtime lamp validation.

## Evidence from this session

- Godot project import: PASS.
- Full lab scene assembly and body switching: PASS in headless mode.
- Geometry toggle preserves mesh resource, arrays and all snow map/profile bytes: PASS.
- Existing Winter 3 optical-profile seam, tyre width, checkpoint and cold-return checks: PASS.
- Structure, version agreement and protected assets against QA70: PASS.
- Headless image capture refusal: expected exit 2, PASS.
- Native GPU compilation, images, visual superiority, device performance, production integration: NOT RUN.

The workspace denied local display socket creation. Its automatic approval policy rejected an escalation request for a TCP-disabled Xorg display. No image was generated or represented as a completed render.
