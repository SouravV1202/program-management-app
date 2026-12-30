# Poster Layout Rules

## Canvas
- Default: A4 portrait print layout, 2480 × 3508 px at 300 DPI.
- Optional social-share export: 2048 × 2048 px square, if enabled by product owner.
- Maintain safe margins of at least 4% of canvas width/height.
- Keep all text and portraits inside the safe area.

## Main sections
1. Decorative header / organization identity.
2. Main program title (largest text).
3. Program date, time and venue.
4. Optional description / short message.
5. Accepted participants section.
6. Decorative footer / organizer identity.

## Participant grid
Use a deterministic grid based on accepted participant count:
- 1–3: one row, centered; large portraits.
- 4–6: 2 columns or 3 columns depending on portrait aspect and available height; keep names readable.
- 7–9: 3 × 3 grid.
- 10–12: 3 columns × 4 rows, smaller portrait cells.
- 13–20: 4 columns, compact cards; consider a second page only if names become unreadable.
- Above 20: use a compact roster or multi-page PDF; do not shrink faces/names below minimum legibility.

These are starting defaults. The supplied sample's visual rhythm and any explicit member-ordering reference take precedence where compatible with readability.

## Portrait treatment
- Use the original profile image bytes from the user record/storage.
- Crop to a consistent portrait frame using `object-fit: cover` / equivalent.
- Center crop around face where face-position metadata exists; otherwise use a safe center crop.
- Use circular or oval frames with consistent border thickness.
- Never synthesize missing people or modify facial identity.
- Missing photo: use a neutral initials/avatar placeholder.
- Show display name beneath or adjacent to each portrait; wrap to at most two lines.

## Responsive layout
Calculate portrait width, row/column count, gap and font size from available canvas dimensions and participant count. Avoid fixed coordinates tied to one sample image.
