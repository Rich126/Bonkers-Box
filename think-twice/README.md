# Think Twice Live

Original Spencer Games live logic quiz. Open `/think-twice/` or choose it in Multiplayer.

Create a room with your name and share its six-character code or invite link. Up to 60 people join before the host starts. **The host is a player** and answers on the same device as their admin controls. Every player starts with **two lives**. A wrong or missing answer costs one life; at zero, the player watches. In a multiplayer game, the last player with lives remaining immediately wins and gets a dedicated trophy page. Solo practice continues through all 15 main rounds. If everyone runs out in the main game, it ends without a winner. Multiple survivors after round 15 enter expert sudden-death tie-breakers until one champion remains. Correct answers stay in; wrong answers and timeouts eliminate a finalist only if at least one contender answers correctly. If everyone misses, every remaining finalist stays for another question. Remaining main-game lives do not grant extra chances in sudden death.

Players choose from four options and lock one answer per question. Answers and explanations appear after all eligible players lock, the server timer expires, or the host explicitly reveals. The host cannot see upcoming questions or the correct answer through the game API before reveal. They keep administration rights at zero lives: pause/resume, add 15 seconds, reveal, advance, void the current question (including reversing its scoring), adjust lives from 0 to 2, remove other players, restart and end. Life adjustments are announced to the room. Leaving transfers hosting to the oldest remaining participant. Restart returns the group to the lobby with two lives each.

There are 150 main-round puzzles, ten choices per stage, with a separate pool of 110 expert tie-breaker variants. Room and browser history exclude already-played questions; an exhausted bank produces an explicit message rather than repeats. Rounds 10–15 require more reasoning. Existing quizmaster patter appears between rounds after reveal. Difficulty is editorial, not a measured population success rate. Answers remain private until reveal. The winner stays visible even if the champion leaves, and voiding a tie-break refunds the lives it removed. The public repository makes this an informal party game rather than a cheat-proof competition.

## Installation

1. For a new installation, apply `supabase/think-twice.sql` once. For an older installation, apply `supabase/think-twice-winners.sql` and `supabase/think-twice-portraits.sql` if not already installed, then `supabase/think-twice-questions.sql`. These upgrades preserve active players, answers and decks.
2. Deploy `supabase/functions/think-twice/{index.ts,questions.mjs,extra-questions.mjs,tie-questions.mjs,avatars.mjs,deno.json}` as the `think-twice` function. Its handler verifies the public API key itself and authenticates each player with a scoped random token; deploy with gateway `verify_jwt=false` for modern publishable keys.
3. Serve this folder, `live/config.js`, `live/supabase.min.js` and the shared language scripts on the existing site. No service-role secret goes into browser code.

Only dedicated `tt_*` tables and RPCs are used; no other game tables are changed. Room decks and answers are private to the server. Only revision signals are readable through Realtime. Five-second authenticated polling also works when WebSockets are blocked. Refresh and browser reopening recover the saved seat from sessionStorage or a room-scoped localStorage backup. Backgrounding or locking a phone never removes its seat or host rights. Away badges appear after 45 seconds without activity. The normal question timer still runs while a phone is locked; the host can pause it. Only explicit Leave, host Remove or the 24-hour room expiry retires a seat. Expired rooms are purged during later room creation. Only one active name per room is allowed.

## Verification

Node 24 is required. From the repository root:

```sh
npm install --prefix .work/test-tools --no-save @electric-sql/pglite@0.6.0 playwright@1.62.1
node think-twice/tests/database.cjs
node think-twice/tests/edge.cjs
NODE_PATH="$PWD/.work/test-tools/node_modules" node think-twice/tests/browser.cjs
```

Use system `/usr/bin/chromium`, set `PARTY_BROWSER_PATH`, or install Playwright Chromium. Tests create an isolated PostgreSQL database, execute the actual SQL and Edge handler, and run three independent browsers through complete games. No production game data is used. Existing rooms retain their saved deck; new question formats apply when creating or restarting a game. Screenshots/logs belong in `.work/think-twice/` and are not published.

## Characters and privacy

Players first create a named contestant with a preset or a free on-device comic portrait. The browser camera/photo picker supplies the source. Canvas processing adds ink outlines, colour quantisation, slight eye exaggeration and an oversized-head comic frame; it is a filter, not a generative-AI likeness service. Crop, zoom and ink settings can be adjusted before joining. No Python server, image API account or paid image service is needed. Optional browser-native face detection only helps framing and stays on device.

“Build your own” needs no photo: choose a starting character, skin tone, hair colour, hairstyle/wig, glasses, hat and earrings. Accessories also work on comic selfies. These are original SVG drawings layered at display time, so changing or removing them never permanently marks the underlying portrait. Compact numeric choices are saved with the contestant and rendered consistently in the room and on the winner page, with English and Spanish controls. The existing `avatar_style` column supports them without a database migration; deploy the updated Edge validator before publishing the frontend.

The original photo remains in browser memory and is never posted. Only a flattened, metadata-free JPEG up to 256×256 and 48,000 characters is shared when the player creates or joins a room. The generated portrait and style are saved locally for reuse. Character image bytes are private in `tt_players`, omitted from normal game snapshots and fetched once per version through authenticated, same-room `avatars` requests in batches of twelve. Other rooms cannot read them. Portraits are cleared when a room closes or is accessed after expiry; expired room rows are deleted on later room creation. Existing other-game records are not involved.

A browser test covers the full creator/photo conversion/sharing flow, a five-minute simulated phone sleep, recovery in a fresh tab with the same player identity, and winner/tie-break play. Physical lock-screen and native camera behaviour should also be checked on the actual iPhone/iPad browsers being used.

## Question bank and no-repeat history

The active main bank has 150 fresh authored multiple-choice questions, ten for each of the 15 stages. The old 30 remain only for saved-game compatibility and are retired from new deals because their earlier exposure cannot be recovered. The 150 fresh questions use English prompts, choices and explanations; the legacy alternate-language fields use English fallback text. Puzzle categories were informed by [this quiz reference](https://quiz-questions.uk/1percentclub-quiz/), with independently written examples and explanations rather than a copied television question bank. Expert tie-breakers have 110 distinct parameter combinations across six families. Their identifiers describe the actual puzzle, without a random suffix that could disguise a repeat.

Apply `supabase/think-twice-questions.sql` after the earlier winner/portrait upgrades, then deploy all five source modules plus `deno.json` (including `extra-questions.mjs`). This additive migration preserves active decks, players and scores and recovers already-shown identifiers from each current deck. Earlier overwritten games cannot be reconstructed. Fresh installations use the updated `think-twice.sql` directly.

Only questions actually presented are added to the private room history. Restarting does not clear it; unreached later stages remain available. A player's browser also retains shown IDs across new rooms and refreshes. Create/join/restart requests contribute these IDs; the server reconciles every joining player's history under a room lock and chooses questions from its own bank. Candidate pools, histories and unrevealed answers remain outside public game snapshots. Arbitrary client decks, answer keys and unknown history IDs are ignored.

For a fresh group, ten complete 15-stage games are available without repeating a main question. A mixture of previously played histories can exhaust a stage sooner. If any stage or the expert pool has no unseen questions left, the action returns a clear exhaustion error and preserves the existing game/history; it never silently reshuffles used questions. This is not an unlimited bank. Personal history is tied to the same browser/site storage; another device or cleared browser data cannot be linked without an account system. Room history remains enforced independently. No other game's leaderboard or storage keys are changed.

## TV spectators
Open `watch.html`, enter the room code, and use Full screen. The lobby also offers Watch on TV. No contestant or host token is created; spectators cannot answer or administer. Room codes grant read-only access including the room’s finished portraits. Answers stay hidden until reveal. Avatar cards show hearts and grey eliminated contestants. Between-round summaries appear on phones and TVs. Apply `think-twice-spectators.sql` then redeploy the Edge function.

Room and TV screens include locally generated QR invitations beside the room code. Scanning opens the regular contestant setup with the code prefilled; no player token or admin access is encoded. The bundled MIT-licensed qrcode-generator 2.0.4 needs no external QR service.
