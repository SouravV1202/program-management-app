# Poster Feature — Phase 1 Implementation Notes

## Confirmed decisions
- Separate `can_generate_poster` permission; active admins bypass this permission.
- Include accepted participants only.
- Acceptance order: `accepted_at` ascending, then `user_id` ascending.
- AI provides layout suggestions/specifications; Flutter renders exact database text and actual profile images.
- PNG and PDF exports.
- Use the supplied `poster_reference/` pack as the visual and layout reference.

## Backend increment
Migration: `supabase/migrations/20261230_poster_generation_permission_and_data.sql`

It adds `profiles.can_generate_poster` and the authenticated RPC
`get_program_poster_participants(p_program_id uuid)`. The RPC checks active account,
program-view permission and poster permission (admins bypass the dedicated permission),
then returns accepted participant profile data in deterministic acceptance order.

## Deployment notes
1. Back up the Supabase database before applying migrations.
2. Apply `20261230_poster_generation_permission_and_data.sql` after
   `20261221_user_permissions_profile_cutoff.sql`.
3. Grant `can_generate_poster = true` only to selected users through an admin-controlled
   workflow. The new column defaults to false.
4. Test with an admin, a permitted non-admin, a non-permitted user, and an inactive user.
5. Do not put a Supabase service-role key or Gemini API key in Flutter client code.

## Important scope note
This increment provides the database permission and secure participant retrieval foundation.
It does not yet add the Flutter POSTER button, AI integration, renderer, or exports.


## Flutter implementation checkpoint (2026-12-30)

The first Flutter integration step is implemented in `lib/main.dart`:

- The signed-in profile query now reads `can_generate_poster`.
- Admin users can see the POSTER action; non-admin users see it only when the permission is true.
- Admin User Management now loads and saves the `can_generate_poster` permission for non-admin users.
- The POSTER action opens a participant preview dialog and calls `get_program_poster_participants(p_program_id)`.
- The preview shows the returned participant order, names, profile image URLs and acceptance timestamps.

This is a data/preview checkpoint only. PNG/PDF rendering, AI layout integration and final poster design are not implemented yet. Run `flutter pub get` and `flutter analyze` on the Windows development machine before testing.
