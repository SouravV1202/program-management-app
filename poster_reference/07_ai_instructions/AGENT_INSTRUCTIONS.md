# Instructions for an AI Coding / Design Agent

You are implementing the Poster Generator feature inside the existing Program Management App.

1. Inspect the actual repository before editing. Identify frontend, backend, database entities, invitation status enum/string, user profile image storage, authentication and existing file-storage abstractions.
2. Do not assume property names or API routes. Verify them in source.
3. Add a `POSTER` action to the selected Program Details UI. Do not create a separate poster app.
4. The API must authorize access to the selected program using existing rules.
5. Fetch program data from the database by program ID. Fetch only accepted invitees and their actual user profile data.
6. Apply the deterministic participant ordering rules in `04_member_ordering/participant_ordering.md`.
7. Render the poster with HTML/CSS and a real browser renderer (e.g. Playwright/Chromium) or an equivalent deterministic renderer.
8. AI may suggest decorative composition or optional copy, but must not invent, correct, or alter program facts, names, dates, times, locations or faces.
9. Render Malayalam using a verified Malayalam font. Test actual glyphs.
10. Export PNG and PDF from the same HTML/layout source.
11. Handle zero accepted participants, missing photos, long names, large participant counts and long program titles.
12. Add unit/integration tests for authorization, accepted-only filtering, stable ordering, missing photos, and export generation.
13. Keep secrets server-side. Never put AI provider keys in frontend code or source control.
14. Preserve all existing program-management functionality and design conventions.
15. Update README/setup documentation and provide a concise change summary.

Do not code until the user explicitly approves implementation.
