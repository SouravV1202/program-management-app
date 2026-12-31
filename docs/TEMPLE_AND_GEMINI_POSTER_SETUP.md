# Temple Master and Gemini Poster Background Setup

## What this update adds

- Admin-only Temple Management page (open the account menu > Temple management).
- Temple records contain temple name, presiding deity/Lord name and optional location.
- Create/Edit Program forms can associate a program with an existing temple.
- Poster Generator has a Generate/Regenerate Gemini AI Background action.
- The Edge Function sends the project's original `sample_poster_original.webp` as a visual reference to Gemini.
- Gemini generates decorative background artwork only. Flutter continues to render factual program text and actual accepted participants/photos.
- Generated backgrounds are saved in the public Supabase Storage bucket `poster-backgrounds`.

## 1. Apply the database migration

Review and run this file in Supabase SQL Editor:

`supabase/migrations/20261230_temple_master_gemini_poster.sql`

It creates `public.temples`, adds nullable `programs.temple_id`, configures RLS, and creates the `poster-backgrounds` Storage bucket.

Existing programs remain valid because `temple_id` is nullable. Add temple records before selecting a temple in Create/Edit Program.

## 2. Create a Gemini API key

Create an API key in Google AI Studio / Gemini API. Check the model availability and pricing/quota for your Google account. Free usage is not guaranteed and quotas can change.

The function currently calls model `gemini-3.1-flash-image` through the Gemini Developer API `generateContent` endpoint. If this model is not enabled for your API key/region/account, update the model ID in `supabase/functions/generate-poster-background/index.ts` to an image-generation model available to your account.

## 3. Configure and deploy the Edge Function

From the Flutter project root, with Supabase CLI installed and the project linked:

```powershell
supabase secrets set GEMINI_API_KEY=YOUR_GEMINI_API_KEY
supabase functions deploy generate-poster-background
```

Supabase provides `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to deployed Edge Functions. Never add the Gemini key or service-role key to Flutter, `--dart-define`, Git, or client-side files.

The function verifies the caller's Supabase session and poster permission before reading the selected program and temple. It uploads the generated PNG using the service role. Do not disable JWT verification for this function.

## 4. Run the Flutter app

```powershell
flutter pub get
flutter analyze
flutter run -d chrome --dart-define=SUPABASE_URL=YOUR_SUPABASE_URL --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```

## 5. Test in this order

1. Sign in as an active admin.
2. Open account menu > Temple management.
3. Add a temple name, Lord/deity name and optional location.
4. Create or edit a program and select that temple.
5. Open POSTER.
6. Click Generate Gemini AI Background.
7. Confirm the generated background reflects the supplied sample style and the selected deity.
8. Confirm program title/date/time/location and participant names/photos remain actual app data.
9. Export PNG and PDF and compare their appearance.
10. Test a user without `can_generate_poster`; the Edge Function should reject the request.

## Important behavior and limitations

- This is a Gemini image-generation API call orchestrated by a Supabase Edge Function; it is not a general autonomous agent.
- Gemini output can vary and may not perfectly reproduce a reference image. Admin preview/regeneration is intentional.
- The supplied sample is passed to Gemini as a visual reference. The model is instructed not to generate text or participant faces.
- Current poster overlay still needs visual verification with the generated background, especially contrast, deity artwork placement and Malayalam font rendering.
- AI image generation may incur charges or be unavailable under a free quota. Check Google AI Studio usage before repeated generation.
