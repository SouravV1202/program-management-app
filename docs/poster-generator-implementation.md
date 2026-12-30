# Poster Generator - implementation notes

## Included in this source update
- Replaces the participant-only dialog action with a dedicated Poster Generator page.
- Calls the existing `get_program_poster_participants(p_program_id)` Supabase RPC.
- Re-applies deterministic order: `accepted_at ASC`, then `user_id ASC`.
- Uses actual program fields (`name`/`program_name`, `program_date`, `start_time`, `location`).
- Displays participant profile photos from `profiles.avatar_url`; missing/broken images use initials.
- Provides PNG sharing and A4 PDF sharing. PDF is generated from the same rendered PNG preview so both exports match.
- Uses a responsive participant column count: 1, 2, 3 or 4 columns based on participant count.

## Required Supabase migration
The project includes `supabase/migrations/20261230_poster_generation_permission_and_data.sql`.
If it has not already been applied to the Supabase project, apply it in the Supabase SQL Editor before testing. The RPC enforces the `can_generate_poster` permission and returns accepted participants only.

## Malayalam font note
The poster uses the `Noto Sans Malayalam` font family name in Flutter text styles. The current ZIP does not include the Noto Sans Malayalam TTF asset. On Android this may fall back to the system Malayalam font; on Chrome it may fall back to an installed browser/system font. For identical offline rendering across devices, add the licensed Noto Sans Malayalam TTF under `assets/fonts/`, register it in `pubspec.yaml`, and verify Malayalam glyph shaping in the target Android and Chrome builds. Do not treat font rendering as verified until tested on the actual devices.

## Build and test
Run from the project root:

```powershell
flutter pub get
flutter analyze
flutter run -d chrome --dart-define=SUPABASE_URL=https://oorxzizaikddevhgxvsc.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```

Test with 0, 1, 3, 7, 12 and 20+ accepted participants, including missing/invalid avatar URLs and long Malayalam names. Confirm the browser permits PNG/PDF sharing; if file sharing is unavailable, use the browser's download/share UI. Also test on Android for WhatsApp sharing.
