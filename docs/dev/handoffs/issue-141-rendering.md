# Rendering emergency investigation · #141

Owner brief on 7 December 2026. ASTRA / Codex. Base qa-channel v0.1.69 at 634836da509bf833c24d3d9f1f8c7696a07d659c. WORKFLOW_REF main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835, Dev Log 2.1.

CONTENT_PLAN — Capture the native framebuffer of the same road and car in race and Replay Studio under DAY, DAWN, GOLDEN HOUR and NIGHT. Hold the pose, weather phase and visible clouds constant while changing the depth projection. Retain the original Builder camera sweep and any matched candidate. Record the actual adapter, transitions, resource measurements, fault controls and outstanding owner evidence.

## Builder reproduction

On QA, the asphalt sits 32 mm above a wider opaque shoulder. At two distant Touge editor poses, hiding the shoulder revealed 28 and 47 interior asphalt pixels at 1080 × 1920. The same poses, seed, geometry and lens orientation with a 12 m near plane gave zero in both cases. The terrain and structure removal controls gave zero. The candidate scales the near plane at overview zoom. Close editing keeps the existing near plane. The far plane stays at 9000 m. The larger grey surfaces in the owner's report still require a matched device capture.

## Race and Studio

ROOT CAUSE UNCONFIRMED. Initial Linux readback at 450 × 800 identified visible asphalt, terrain and opaque body paint through 48 matched cases. NIGHT's two sky-only images were byte-identical in each scene. Production atmosphere, artwork and both replay paths use the QA implementation.

Black Box #131 owns the existing endurance driver. It runs in a separate checkout at 6f8de20be4e5a06f362704fb36c5505c2380f5c6. PRs #131, #136 and #140 received scope and path coordination. Tests, measured outcomes and artifact provenance are being attached to the draft.
