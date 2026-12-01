# Feature status at QA v0.1.63
A = verified existing underlying capability (new UI placement may still be C). B = owner-approved future direction, not working code. C = proposed feature requiring approval.
| Feature | Status | Evidence / boundary |
|---|---|---|
| Main menu / race / garage / profile / settings / pause / results | A | boot.gd and ui scripts |
| PC/Web compact HUD, top-down/chase/chase close | A | hud_style.gd, race.gd |
| Landscape redesign and responsive safe-area layout | C | design scope approved for concepts, implementation pending |
| Touch joystick, GAS/BRAKE, signature handbrake | A | race_touch.gd, binary pointer hold |
| Actual 3 star scoring and local run history | A | race_results.gd STAR_RATES, player_progress.gd |
| Five stars and star unlock progression | B | owner direction, migration/thresholds separate |
| Local points ranking; time tie-break | A | sorted_by_score |
| Dedicated leaderboard screen, Full/Minimal HUD, scale/opacity, reduced motion | C | presentation proposals |
| Park demonstration ghost | A | park_ghost.gd |
| Personal best and star ghosts | B | planned; not implemented global selector |
| 2-player LAN host/join IP, ready, Park collisions, time of day | A | net_protocol/session/lobby |
| Room code, Internet/global rank | not in scope | no implementation evidenced |
| Existing car profiles, speed-dependent steering | A | car_catalog, drive_model, car JSON |
| REAL_POWER_TEST automatic gears | A | diagnostic, no recorded runs |
| Power, torque and mass read-only | A | profile data with source/estimate; not measured car |
| Stock/welded/LSD/sport/pro differential | B | future; current baseline does not simulate selectable diff |
| Pro adjustable final drive and steering kits | B | future; unknown actual ratios, no fabricated values |
| Engine/turbo/transmission/suspension/tyres/brake/weight parts | C | no player upgrade system verified |
| Paint, associated livery and wheel presets, Signature reset | A | car_cosmetics and per-car JSON |
| Drag rotation and auto camera framing | A | garage.gd |
| Manual zoom, decals/layers/symmetry/draft Save Apply | C | no working editor verified |
| Node Editor add/delete, set start, reverse, smooth, undo, zoom/pan | A | track_editor.gd |
| Terrain Builder draw/erase/move, undo/redo, terrain fitting | A | terrain_builder.gd |
| Automatic bridge/terrain treatment | A | terrain builder fitting; not arbitrary per-node bridge toggle |
| OPEN/SAVE/SAVE AS/RENAME/Trash/Restore | A | player_track_store.gd, both editors, boot |
| Numeric inspector, manual bridge/radius/height controls | C | future; no schema change approved |
| Renderer upgrade / engine migration | C | separately benchmark; not authorised |
No UI mockup is an implementation claim. All A capabilities must be retested against current integration head before work.
