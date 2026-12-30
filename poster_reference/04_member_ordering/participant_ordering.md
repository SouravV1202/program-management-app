# Participant Ordering Rules

## Confirmed behavior
- Include only accepted participants. In the current database, acceptance is represented by a row in `public.program_participants`; there is no separate response-status column.
- Primary sort: `accepted_at` ascending (earliest acceptance first).
- Secondary sort: `user_id` ascending for deterministic ordering when timestamps are equal.
- Apply this ordering once to the poster data model and reuse it for preview, PNG and PDF.
- Never reorder randomly or rely on database return order.

## Data source
- `program_participants.user_id`
- `program_participants.accepted_at`
- `profiles.full_name`
- `profiles.avatar_url`

## Missing profile details
- Missing `full_name`: use a neutral fallback label only if the application data permits it; do not invent a name.
- Missing `avatar_url` or failed image load: use a neutral initials/avatar placeholder.
