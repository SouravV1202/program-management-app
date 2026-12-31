
// Supabase Edge Function: generate-poster-background
//
// Required Supabase secrets:
//   GEMINI_API_KEY
//
// Supabase automatically provides:
//   SUPABASE_URL
//   SUPABASE_SERVICE_ROLE_KEY
//
// Reference image:
//   poster-backgrounds/sample_poster_original.webp
//
// Gemini generates decorative artwork only.
// Actual program details and participant information
// are rendered by Flutter.

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return json({ error: "Method not allowed." }, 405);
  }

  try {
    // --------------------------------------------------
    // 1. Environment configuration
    // --------------------------------------------------

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const geminiKey = Deno.env.get("GEMINI_API_KEY");

    if (!supabaseUrl || !serviceKey) {
      return json({
        error: "Supabase environment configuration is missing.",
      }, 500);
    }

    if (!geminiKey) {
      return json({
        error: "GEMINI_API_KEY secret is not configured.",
      }, 500);
    }

    // --------------------------------------------------
    // 2. Authenticate user
    // --------------------------------------------------

    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.replace(/^Bearer\s+/i, "");

    if (!token) {
      return json({ error: "Authentication required." }, 401);
    }

    const userResponse = await fetch(
      `${supabaseUrl}/auth/v1/user`,
      {
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${token}`,
        },
      },
    );

    if (!userResponse.ok) {
      return json({ error: "Invalid session." }, 401);
    }

    const user = await userResponse.json();

    // --------------------------------------------------
    // 3. Check user permissions
    // --------------------------------------------------

    const profileResponse = await fetch(
      `${supabaseUrl}/rest/v1/profiles?id=eq.${encodeURIComponent(user.id)}&select=role,is_active,can_view_program,can_generate_poster`,
      {
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`,
        },
      },
    );

    if (!profileResponse.ok) {
      console.error(
        "Profile lookup failed:",
        await profileResponse.text(),
      );

      return json({ error: "Could not verify user permissions." }, 500);
    }

    const profiles = await profileResponse.json();
    const profile = profiles?.[0];

    if (
      !profile?.is_active ||
      !(
        profile.role === "admin" ||
        (profile.can_view_program && profile.can_generate_poster)
      )
    ) {
      return json({
        error: "You do not have permission to generate posters.",
      }, 403);
    }

    // --------------------------------------------------
    // 4. Read program ID
    // --------------------------------------------------

    const body = await req.json();
    const programId = String(body.program_id ?? "");

    if (!/^[0-9a-f-]{36}$/i.test(programId)) {
      return json({ error: "Valid program_id is required." }, 400);
    }

    // --------------------------------------------------
    // 5. Fetch program
    // --------------------------------------------------

    const programResponse = await fetch(
      `${supabaseUrl}/rest/v1/programs?id=eq.${encodeURIComponent(programId)}&select=id,temple_id,status`,
      {
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`,
        },
      },
    );

    if (!programResponse.ok) {
      console.error(
        "Program lookup failed:",
        await programResponse.text(),
      );

      return json({ error: "Could not retrieve program details." }, 500);
    }

    const programs = await programResponse.json();
    const program = programs?.[0];

    if (
      !program ||
      (program.status !== "Published" && profile.role !== "admin")
    ) {
      return json({
        error: "Program not found or not available.",
      }, 404);
    }

    if (!program.temple_id) {
      return json({
        error: "Select a temple for this program before generating its devotional background.",
      }, 400);
    }

    // --------------------------------------------------
    // 6. Fetch temple details
    // --------------------------------------------------

    const templeResponse = await fetch(
      `${supabaseUrl}/rest/v1/temples?id=eq.${encodeURIComponent(program.temple_id)}&select=temple_name,lord_name,location`,
      {
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`,
        },
      },
    );

    if (!templeResponse.ok) {
      console.error(
        "Temple lookup failed:",
        await templeResponse.text(),
      );

      return json({ error: "Could not retrieve temple details." }, 500);
    }

    const temples = await templeResponse.json();
    const temple = temples?.[0];

    if (!temple) {
      return json({ error: "Temple details were not found." }, 404);
    }

    // --------------------------------------------------
    // 7. Download reference poster from Supabase Storage
    // --------------------------------------------------

    const referencePath = "sample_poster_original.webp";

    const referenceResponse = await fetch(
      `${supabaseUrl}/storage/v1/object/poster-backgrounds/${referencePath}`,
      {
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`,
        },
      },
    );

    if (!referenceResponse.ok) {
      const errorText = await referenceResponse.text();

      console.error(
        "Reference poster download failed:",
        errorText,
      );

      return json({
        error: "Could not load the reference poster from Supabase Storage.",
      }, 500);
    }

    const referenceBytes = new Uint8Array(
      await referenceResponse.arrayBuffer(),
    );

    if (referenceBytes.length === 0) {
      return json({
        error: "Reference poster image is empty.",
      }, 500);
    }

    // Convert image bytes to Base64.
    let binary = "";

    for (const byte of referenceBytes) {
      binary += String.fromCharCode(byte);
    }

    const referenceBase64 = btoa(binary);

    // --------------------------------------------------
    // 8. Prepare Gemini prompt
    // --------------------------------------------------

    const prompt = `
Create a high-quality, print-ready decorative BACKGROUND ONLY
for an A4 portrait Kerala Hindu temple programme poster.

VISUAL STYLE:
Traditional Kerala devotional event poster.
Warm ivory and cream parchment background.
Deep maroon and antique gold ornamental double borders.
Symmetrical floral garlands near the upper corners.
Subtle brass nilavilakku oil lamps near the lower side corners.
Traditional Kerala temple architectural motifs.
Delicate gold filigree and floral ornamentation.

TEMPLE:
Temple name: ${temple.temple_name}
Presiding deity / Lord: ${temple.lord_name}
Temple location: ${temple.location ?? "Not supplied"}

Create a respectful devotional visual theme inspired by
the specified presiding deity.

If the deity is a specific Hindu god or goddess,
include a tasteful traditional devotional illustration
or symbolic motif appropriate to that deity.

LAYOUT REQUIREMENTS:
Keep the central 72 percent of the canvas mostly clean,
light ivory and low-detail.

Flutter will overlay:
- Program title
- Date and time
- Location
- Real participant portraits
- Participant names

Leave clear open space in the central-lower area
for multiple portrait frames.

Decorations should primarily frame the edges and top.

STRICT REQUIREMENTS:
- No words.
- No letters.
- No numbers.
- No typography.
- No logos.
- No watermarks.
- No human crowds.
- No participant portraits.
- No unrelated deity illustrations.
- Do not render program details.

Artwork only.
A4 portrait composition.
`;

    // --------------------------------------------------
    // 9. Generate image using Gemini
    // --------------------------------------------------

    const geminiResponse = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-3.1-flash-image:generateContent?key=${encodeURIComponent(geminiKey)}`,
      {
        method: "POST",

        headers: {
          "Content-Type": "application/json",
        },

        body: JSON.stringify({
          contents: [
            {
              role: "user",
              parts: [
                {
                  text:
                    prompt +
                    "\nUse the attached sample poster as the primary visual reference for ornamental framing, balance and traditional styling. Adapt it to portrait A4 composition.",
                },
                {
                  inlineData: {
                    mimeType: "image/webp",
                    data: referenceBase64,
                  },
                },
              ],
            },
          ],

          generationConfig: {
            responseModalities: ["IMAGE"],
            imageConfig: {
              aspectRatio: "3:4",
              imageSize: "2K",
            },
          },
        }),
      },
    );

    const geminiData = await geminiResponse.json();

    if (!geminiResponse.ok) {
      console.error("Gemini API error:", geminiData);

      return json({
        error:
          geminiData?.error?.message ??
          "Gemini image generation failed.",
      }, 502);
    }

    const parts =
      geminiData?.candidates?.[0]?.content?.parts ?? [];

    const imagePart = parts.find(
      (part: any) => part.inlineData?.data,
    );

    if (!imagePart) {
      return json({
        error:
          "Gemini did not return an image. Check model access and API quota.",
      }, 502);
    }

    // --------------------------------------------------
    // 10. Convert generated image
    // --------------------------------------------------

    const imageBytes = Uint8Array.from(
      atob(imagePart.inlineData.data),
      (character) => character.charCodeAt(0),
    );

    // --------------------------------------------------
    // 11. Upload generated background to Supabase Storage
    // --------------------------------------------------

    const objectPath =
      `${programId}/${crypto.randomUUID()}.png`;

    const uploadResponse = await fetch(
      `${supabaseUrl}/storage/v1/object/poster-backgrounds/${objectPath}`,
      {
        method: "POST",

        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`,
          "Content-Type": "image/png",
          "x-upsert": "true",
        },

        body: imageBytes,
      },
    );

    if (!uploadResponse.ok) {
      const errorText = await uploadResponse.text();

      console.error("Storage upload failed:", errorText);

      return json({
        error: "Generated image could not be saved to Supabase Storage.",
      }, 502);
    }

    // --------------------------------------------------
    // 12. Return generated image URL
    // --------------------------------------------------

    const publicUrl =
      `${supabaseUrl}/storage/v1/object/public/poster-backgrounds/${objectPath}`;

    return json({
      background_url: publicUrl,
      temple_name: temple.temple_name,
      lord_name: temple.lord_name,
      model: "gemini-3.1-flash-image",
    }, 200);

  } catch (error) {
    console.error("Poster generation error:", error);

    return json({
      error:
        error instanceof Error
          ? error.message
          : "Unexpected server error.",
    }, 500);
  }
});

// --------------------------------------------------
// JSON response helper
// --------------------------------------------------

function json(value: unknown, status = 200) {
  return new Response(JSON.stringify(value), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}
