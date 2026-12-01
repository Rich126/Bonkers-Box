# Pit Stop Sprint

Use **J** for the jack, **1–4** (top row or number pad) for front-left, front-right, rear-left and rear-right wheels, and **Space** to release the car. Hold to loosen/tighten; tap to remove/fit. Wheels can be serviced in any order, including all four through each stage in 1,2,3,4 order. Only one hold runs at a time; completed actions support overlapping key releases.

Wait for the car, raise it, secure all four tyres, lower it and wait for green. Early work or unsafe release adds three seconds. The theoretical optimum remains 5.100 seconds. Touch controls use the same rules. The highlighted wheel is a focus cue.

Any-order checked runs use `pitstop-v4` and local storage `spencer_pitstop_results_v4`. Earlier v1/v2/v3 records remain available in the format selector. The backend still issues v3 runs to cached clients and validates in-flight v3 replays using `pit-core-v3.js`.

Apply `supabase/pitstop-ranked.sql`, then `supabase/pitstop-any-order.sql` for a fresh backend. The additional SQL preserves existing results, permits v4 records, adds a server-only v4 run issuer and saves the ruleset from the original challenge. Deploy all files in `supabase/functions/pitstop-ranked/` together with the frontend.

Checks: `node pit-stop/tests/core.cjs`, `node pit-stop/tests/replay.cjs`, `node pit-stop/tests/edge.cjs`, `node pit-stop/tests/browser.cjs`. Set `PIT_LANGUAGE=es` for the Spanish browser check. The isolated PostgreSQL check is `node pit-stop/tests/database.cjs` with pinned `@electric-sql/pglite@0.6.0` supplied through `PIT_PGLITE_MODULE`.
