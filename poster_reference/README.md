# Program Manager Poster Reference

This folder defines the fixed poster design for the Program Manager app.

## Master reference
- `01_sample_posters/master_reference_poster.webp` is the authoritative visual reference.
- Treat it as a layout/style reference, not as a finished background: it already contains sample people and sample text that must not appear in generated posters.

## Required implementation approach
Build the poster deterministically in Flutter (or another deterministic renderer) using a fixed layout template and positioned text/photo layers. Do not ask an image-generation model to redraw the whole poster. AI-generated output can alter faces, Malayalam text, spacing and frame counts.

## Files
- `06_layout_rules/POSTER_LAYOUT_RULES.md` — complete visual and rendering rules.
- `05_member_ordering/ORDERING_RULE.txt` — participant order and empty-slot behaviour.
- `02_predefined_backgrounds/` — clean background/template assets to be added after the sample artwork is separated from its sample photos and text.
- `03_fonts/` — licensed Malayalam and Latin font files to be added.
- `04_logo_and_assets/` — approved deity images, temple branding and decorative assets to be added.

## Important
The sample image is approximately 1265 × 1152 pixels (aspect ratio about 1.098:1). Preserve this aspect ratio for generated output unless a higher-resolution master template is created with the same proportions.
