# Phase 0 — Obsidian theme foundation

Implemented from `obsidian/DESIGN.md` in the supplied Stitch ZIP.

- Near-black background `#09090B`.
- Violet primary `#A78BFA`.
- Emerald tertiary/success `#34D399`.
- Error red `#EF4444`.
- Zinc surfaces and `#27272A` borders.
- Flat cards with 8px corners and no elevation.
- Violet focused input border, outlined secondary buttons, and violet filled primary buttons.
- Geist is declared as the application font family.

## Font asset limitation

The supplied Stitch ZIP does not contain Geist `.ttf` or `.otf` font files, and the Flutter project did not contain them either. Flutter therefore uses its platform fallback until the actual Geist font files are added and declared in `pubspec.yaml`. The family name is already set to `Geist`; this alone does not bundle the font.

## Theme mode

The supplied `obsidian/DESIGN.md` explicitly says never use light backgrounds. `AppTheme.light()` is retained as a compatibility entry point but returns the Obsidian dark theme. The existing theme controller and preference storage were not removed.
