# Poster Layout Rules — Master Reference Version 2

## 1. Authority and design fidelity

The image at `01_sample_posters/master_reference_poster.webp` is the single master visual reference. Match its overall composition as closely as possible: aspect ratio, border silhouette, cream centre, maroon side/bottom treatment, gold outlines, floral garlands, leaves, deity medallions, hanging lamps, participant photo grid, bottom maroon information panel and floral/peacock/lamp decorations.

Do not modernise, simplify, restyle, randomly decorate or rearrange the design. Do not substitute a different layout based on participant count.

**Implementation rule:** render the poster using a fixed template and deterministic image/text composition. Do not use a generative image model to recreate the complete poster: it can distort faces, produce incorrect Malayalam characters and change layout positions. The sample contains example photos and text; never reuse those as actual program data.

## 2. Canvas and output dimensions

- Use portrait-oriented composition as shown in the reference image; note that the supplied reference itself is approximately 1265 × 1152 px (about 1.098:1). Match the supplied image's exact width-to-height ratio rather than assuming A-series portrait paper.
- Use a high-resolution logical canvas of 1265 × 1152 units, or scale all positions proportionally to an equivalent higher resolution.
- Keep the same canvas ratio for PNG and PDF exports.
- Preserve safe margins and keep all content inside the inner gold border.
- Do not crop, stretch or distort the entire canvas.

## 3. Fixed header and decorative areas

- Keep the top floral marigold garland and green leaf arrangement fixed.
- Keep the deity/temple image medallions at the upper left and upper right, with circular gold frames.
- Keep the main Malayalam title centred in the same upper region, with the same bold, dark-maroon display treatment.
- Keep the secondary heading/subheading centred below the main title.
- Preserve the gold ornamental divider and the two hanging brass lamps around the upper photo area.
- Use approved supplied deity artwork and decorative assets. Do not generate substitute religious imagery or change the approved artwork.

## 4. Participant photo grid — fixed 10 slots

The reference contains **10 fixed oval photo slots** arranged as three rows:

- Row 1: 3 slots.
- Row 2: 3 slots.
- Row 3: 4 slots.

Keep every slot's position, size, vertical oval shape, gold frame thickness and spacing fixed to the master reference. The exact slot geometry should be measured once from the clean template and stored as normalized coordinates (0.0–1.0) so it scales with the canvas.

### Filling rules
1. Query only participants whose program response is `accepted`.
2. Sort them using `05_member_ordering/ORDERING_RULE.txt`.
3. Fill slots sequentially from left to right, then top to bottom.
4. For each participant, load their actual profile photo and display name from the database.
5. Crop photos with a centred `cover` fit inside the oval clip. Do not stretch faces or change facial features.
6. If fewer than 10 people accepted, leave every unused slot visibly empty while retaining its gold oval frame and original position.
7. Never enlarge photos, redistribute gaps, centre a smaller group, collapse rows or move the bottom panel upward.
8. If more than 10 people accepted, show the first 10 according to the ordering rule. Do not add an eleventh slot or change the template. Show a clear count/overflow note in the app UI, not by modifying the poster layout, unless the owner approves a new template version.
9. A missing or invalid profile photo must leave that slot empty or show the approved neutral placeholder. Never use a random image or an AI-generated face.

Participant count in the bottom panel/header must reflect the actual accepted count, even if the template displays only 10 photos.

## 5. Bottom information panel

- Keep the large ornate maroon panel at the bottom in the exact reference position and proportions.
- Preserve its gold ornamental outline and decorative side details.
- Keep the Malayalam copy hierarchy: small explanatory line, highlighted program/event line, large main event title, then date/time line.
- Centre each line and use the matching Malayalam font style and colours.
- Populate program/temple/event wording, date and time from the selected program and linked temple data.
- Use a deterministic text-fit rule: reduce font size within a defined minimum/maximum range or wrap within the same text area. Never move the panel or other poster elements to fit text.
- Do not invent missing temple names, event text or date/time. If a required field is missing, show a validation message before export.

## 6. Typography and Malayalam rendering

- Use an approved Malayalam font with correct shaping and glyph coverage. Bundle the licensed font in `03_fonts/` and use the same font consistently in PNG/PDF rendering.
- Use a bold display face for the main heading and a readable Malayalam face for supporting lines, matching the sample's hierarchy.
- Use a compatible Latin font for numeric date/time and any Latin participant names.
- Preserve weight, alignment, line spacing and relative sizes from the sample.
- Never render Malayalam text through an image-generation model. Render it with the app's text engine to avoid spelling and glyph errors.
- Verify Malayalam shaping in both PNG and PDF exports.

## 7. Colours and artwork

Use the reference image as the colour source. Main palette:
- Warm cream / ivory background.
- Deep maroon / red for headings, outer panels and side accents.
- Metallic gold for borders, oval frames, ornaments and highlights.
- Green for leaves and peacock-feather foliage.
- Marigold orange/yellow and white for garlands.

Do not use arbitrary gradients, extra colours, unrelated clip-art or decorative elements not present in the reference.

## 8. Data mapping

Use live data from Supabase:
- Program name, date, start time, location and description: `programs`.
- Temple name and approved temple artwork, where configured: `temples`.
- Accepted user IDs and acceptance state: `program_participants`.
- Participant display name and avatar URL: `profiles`.

Use the existing secure participant RPC or a server-authorised query. Do not expose service-role credentials in Flutter. Do not hardcode sample names, images, dates or locations.

## 9. Export and quality checks

- Export PNG at high resolution with no clipping or unexpected transparency.
- Export PDF using the same rendered composition and aspect ratio; do not reflow the poster into a different layout.
- Ensure every photo is clipped inside its oval frame and remains within the gold border.
- Ensure Malayalam text is correctly shaped, readable and not clipped.
- Ensure all 10 frames remain in place for participant counts from 0 through 10.
- Test at least 1, 3, 6 and 10 accepted participants. Verify that only image/name contents change; the template geometry must not change.
- Test missing avatar, long participant name, long program title and missing required program fields.

## 10. Prohibited behaviour

- No layout changes based on participant count.
- No horizontal/landscape photo frames; all participant frames are vertical ovals.
- No deletion of unused photo frames.
- No rearrangement, scaling or repositioning of slots.
- No generated/replaced faces or retouching that changes identity.
- No AI-generated Malayalam lettering.
- No replacement of the master design with a modern or generic poster.
- No sample participant photos or sample event details in production output.
