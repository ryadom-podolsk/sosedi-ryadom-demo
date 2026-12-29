# Edge Function inventory — 2026-12-29

This is a source snapshot retrieved from the active Supabase project `sosedi-ryadom` (project ref `ncojmpqreannxvyvntnk`). It is not a full Supabase backup.

## Function

- Name/slug: `yandex-address`
- Status at inspection: ACTIVE
- Deployed version: 9
- JWT verification: disabled (`verify_jwt=false`)
- Import map: disabled
- Source: [`supabase/functions/yandex-address/index.ts`](../functions/yandex-address/index.ts)

## Runtime secrets (names only)

The function expects two Supabase Edge Function secrets:
- `YANDEX_SUGGEST_API_KEY`
- `YANDEX_GEOCODER_API_KEY`

Secret values are intentionally not exported or committed. They must be provisioned securely in the destination environment before deployment.

## Behavior

- Handles CORS preflight (`OPTIONS`) and `POST` only.
- Allows browser origin `https://ryadom-podolsk.github.io`.
- Supports `suggest` (Yandex address suggestions) and `geocode` (selected URI or text).
- Limits suggestion/geocode text to 300 characters and URI to 2000 characters.
- Uses Yandex Suggest API and Geocoder API.
- Returns upstream JSON; errors are logged and exposed as a generic 500 response.

## Migration cautions

1. The allowlisted origin is currently the GitHub Pages origin. Update it only when the production frontend origin is finalized.
2. `verify_jwt=false` is the current observed deployment setting. Reassess before production; do not silently change behavior during migration.
3. Recreate the two secrets securely at the destination; never put their values in Git.
4. This source snapshot does not export deployment logs, secret values, or provider-side Yandex settings.
