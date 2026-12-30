# Poster Generation Prompt (Agent Template)

Create a polished, print-ready Kerala traditional event poster using the supplied sample as visual inspiration, not as a pixel-level template.

## Data contract
Populate every factual field from the selected program and database:
- Program title: `{{program.title}}`
- Description: `{{program.description}}`
- Date: `{{program.date_ist}}`
- Start/end time: `{{program.start_time_ist}}` / `{{program.end_time_ist}}`
- Venue: `{{program.location}}`
- Organizer: `{{program.organizer_name}}`
- Accepted participants: `{{participants}}`

Each participant contains:
- `display_name`
- `profile_image_url` or a server-resolved image
- stable ordering key

## Design direction
Use warm ivory, deep maroon and antique gold; subtle Kerala floral and brass-lamp motifs; refined ornamental framing; a strong Malayalam-capable title treatment; balanced participant portrait grid.

## Non-negotiable constraints
- Do not invent missing values. Omit optional fields or show an approved fallback.
- Do not translate or rewrite names.
- Do not use AI-generated substitutes for participant photographs.
- Do not alter facial identity.
- Do not bake text into an AI-generated background. Render all text with HTML/CSS using the supplied data.
- Respect participant ordering rules.
- Make portrait grid adaptive to participant count.
- Ensure all text is legible and not clipped.
- Produce matching PNG and PDF outputs.
