# Program Management App — Poster Reference Pack

This folder is the design and implementation reference for the dynamic program poster feature.

## Included
- `01_sample_posters/`: original user-supplied poster.
- `04_member_ordering/`: participant ordering rules (currently a placeholder until the exact ordering rule is supplied).
- `05_layout_notes/`: layout behavior and participant grid breakpoints.
- `06_design_rules/`: typography, colors, sizing, image treatment, spacing and styling.
- `07_ai_instructions/`: instructions for any coding/design AI agent.
- `08_generated_concepts/`: a redesigned visual concept generated from the supplied sample.

## Important implementation rule
The generated concept is a visual direction/reference, not the final data source. Production posters must render program text, dates, times, location, and participant names from the selected program and database. Do not trust text baked into an AI-generated image. Do not use AI to invent, redraw, or alter participant identities.

## Current app assumptions
- A poster is generated for one selected program.
- Include only participants whose invitation/response status is `Accepted`.
- Participant names and profile photos come from the user table/profile records.
- Program times are displayed in IST (`Asia/Kolkata`).
- Export formats: PNG and PDF.
- Existing app business rules and authorization must remain in force.

## Pending confirmation
1. Exact participant ordering rule from the user's reference folder.
2. Exact Malayalam wording/spelling and whether the supplied event date is fixed or only sample content.
3. Preferred final print size (default proposal: A4 portrait, with a high-resolution social-share PNG).
4. App logo/organization logo, if any.
