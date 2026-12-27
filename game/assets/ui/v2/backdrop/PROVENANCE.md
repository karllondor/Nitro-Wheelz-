# UI/UX 2.0 backdrop plate — provenance

File: `garage_background.png` (1672 x 941, RGB PNG), SHA-256
`6ad66f8b62106b24b960df18e1ffd43c5c4ad089db60d9b7b0a19d57d3268113`.

- **Source:** the owner's APPROVED empty underground-garage plate, `art/garage-background.png` in the owner review
  package (`docs/dev/handoffs/evidence/ui-v2/task-01/owner-review-20261201/`, SHA256SUMS.txt verified). Byte-identical copy:
  not resized, re-encoded or retouched.
- **Owner decision (2026-12-01, `docs/dev/handoffs/ui-v2-task-01-owner-polish.md` §2):** approved for use as the backdrop;
  no baked car, no vehicle reflection, no UI. The actual in-game car is layered separately (hero art in `../hero/`).
- **Use:** `scripts/ui/v2/nw_backdrop.gd` cover-fits it behind the menus (with gradient shades for legibility) and the
  Results banner crops it (`race_results.gd`). Drawn as one texture region; no shader, no per-frame work.
- **Generated lettering:** the "NITRO WHEELZ" banners painted into the plate are scenery from the generated art, NOT the
  authoritative logo; the menus always show the official `assets/brand/nitro_wheelz_logo.svg`. The header shade keeps the
  plate lettering subdued.
- The concept with the red Lada (`art/garage-hero-direction.png`) is a direction reference only and is NOT shipped.
