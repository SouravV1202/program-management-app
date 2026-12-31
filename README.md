# Program Management App (Flutter starter)

This is a Flutter Android starter project for the approved Program Management application. It uses Supabase Auth and PostgreSQL. The included mobile screens support sign-in, viewing published programs, admin program creation, participant acceptance and participant withdrawal.

## Requirements
- Flutter SDK (stable)
- Android SDK / Android Studio command-line tools
- A Supabase project

## Configure Supabase
1. Create a Supabase project at https://supabase.com.
2. Open SQL Editor and run `supabase/schema.sql`.
3. Create the first admin user in Supabase Authentication.
4. Insert that user's profile using the SQL Editor, replacing the UUID and details:

```sql
insert into public.profiles (id, full_name, email, role, is_active)
values ('AUTH_USER_UUID', 'Administrator', 'admin@example.com', 'admin', true);
```

5. Deploy the `admin-create-user` Edge Function using the Supabase CLI. Configure its secrets securely. Never place the service-role key in the mobile app.
6. Copy the Project URL and anon/publishable key from Supabase project settings.

## Generate Android platform scaffolding

This source bundle contains the Flutter application code and backend setup. On a machine with Flutter installed, run this once from the project root to generate the standard Android Gradle project files:

```bash
flutter create . --platforms=android
```

## Run on Android

```bash
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLIC_ANON_KEY
```

## Build APK

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLIC_ANON_KEY
```

Expected APK path:
`build/app/outputs/flutter-apk/app-release.apk`

## Important implementation notes
- The Supabase service-role key must never be embedded in Flutter or Angular.
- The included withdrawal function implements the approved interpretation: withdrawal is blocked when the program is fully booked and on/after its program date.
- The app is a starter, not a production-certified release. Complete security review, test the SQL in a non-production Supabase project, and test on physical Android devices before deployment.
- The first admin is provisioned manually. The included Edge Function supports admin-created normal user accounts.
- The current mobile UI is a functional starting point; editing/cancellation, admin participant management, user-management UI, and the Angular web app remain to be implemented.

## Poster Generator

The program card's `POSTER` action opens the poster preview and export screen. It loads accepted participants through `get_program_poster_participants`, orders them by `accepted_at` and then `user_id`, and supports PNG/PDF sharing. See `docs/poster-generator-implementation.md` for setup and verification notes.

Before testing, ensure the poster permission/data migration in `supabase/migrations/20261230_poster_generation_permission_and_data.sql` has been applied to the Supabase project, then run `flutter pub get`.

## Poster Generator

The program card's `POSTER` action opens the poster preview and export screen. It loads accepted participants through `get_program_poster_participants`, orders them by `accepted_at` and then `user_id`, and supports PNG/PDF sharing. See `docs/poster-generator-implementation.md` for setup and verification notes.

Before testing, ensure the poster permission/data migration in `supabase/migrations/20261230_poster_generation_permission_and_data.sql` has been applied to the Supabase project, then run `flutter pub get`.


## Temple Master and Gemini Poster Background

See `docs/TEMPLE_AND_GEMINI_POSTER_SETUP.md` for the SQL migration, Gemini API key setup, Supabase Edge Function deployment and test checklist. The Gemini key must be stored as a Supabase Edge Function secret and must never be placed in Flutter.
