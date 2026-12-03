# Nitro Wheelz unified icon library

93 standalone SVG sources. Twelve approved Main Menu and Developer assets are copied byte-for-byte from QA v0.1.65 (see manifest for origin). The other 81 are newly drawn monochrome vectors for the same visual family. No external font glyphs, stock icon library, raster tracing or third-party asset downloads. The reference is not a runtime migration or final small-size acceptance.

- Canvas: 24×24; intrinsic 96×96; outline generally 1.7 units; round caps and joins; neutral white #F8F9FC. Recolour via runtime modulate or a single rasterizer, not independent source variants. Filled play/star and optical pause variants intentional.
- Preserve stable semantic keys, including legacy aliases in ../ICON_MANIFEST.json. Resolve legacy star to star-filled and star_outline to star (outline); use canonical filenames internally so alias resolution cannot recurse. Preserve the original menu artwork and driving controls (pedals, joystick, handbrake) rather than replacing them with generic symbols.
- Import SVGs once through a unified registry. Validate Godot 4.7.2 import and actual 18/24/32/48 px rasterization, contrast and legibility, caching, tint, disabled appearance and no layout shifts. Add missing semantic icons only through this registry. Avoid drawing icon text using OS glyph fallback. Navigation back means a left arrow, not X. Help is a question mark in a circle.

See [visual catalog](../references/icon-catalog.svg). Keep this reference unchanged; any revised vectors require an explicit new revision and review.
