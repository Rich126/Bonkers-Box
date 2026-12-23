# Think Twice Live

Original Spencer Games live logic quiz. Open `/think-twice/` or choose it in Multiplayer.

Create a room with your name and share its six-character code or invite link. Up to 60 people join before the host starts. **The host is a player** and answers on the same device as their admin controls. Every player starts with **two lives**. A wrong or missing answer costs one life; at zero, the player watches. After 15 increasingly challenging rounds, everyone with a life remaining wins together. If everyone runs out earlier, the game ends without a winner.

Players choose from four options and lock one answer per question. Answers and explanations appear after all eligible players lock, the server timer expires, or the host explicitly reveals. The host cannot see upcoming questions or the correct answer through the game API before reveal. They keep administration rights at zero lives: pause/resume, add 15 seconds, reveal, advance, void the current question (including reversing its scoring), adjust lives from 0 to 2, remove other players, restart and end. Life adjustments are announced to the room. Leaving transfers hosting to the oldest remaining participant. Restart returns the group to the lobby with two lives each.

There are 30 original bilingual puzzles, two variants per stage; a game selects one per stage and rotates choice positions. Rounds 10–15 add extra reasoning steps. Original, bilingual quizmaster patter appears between rounds after reveal. Questions are not copied from a television programme. Difficulty is an editorial progression, not a measured population success rate. Replays can repeat puzzles. The repository is public, so this is an informal party game rather than a cheat-proof competition.

## Installation

1. Apply `supabase/think-twice.sql` once to the existing Supabase project.
2. Deploy `supabase/functions/think-twice/{index.ts,questions.mjs,deno.json}` as the `think-twice` function. Its handler verifies the public API key itself and authenticates each player with a scoped random token; deploy with gateway `verify_jwt=false` for modern publishable keys.
3. Serve this folder, `live/config.js`, `live/supabase.min.js` and the shared language scripts on the existing site. No service-role secret goes into browser code.

Only dedicated `tt_*` tables and RPCs are introduced. Room decks and answers are private to the server. Only revision signals are readable through Realtime. Five-second authenticated polling also works when WebSockets are blocked. Refresh reconnects using sessionStorage; disconnected seats expire after 90 seconds, rooms after 24 hours. Old closed rooms are removed during later room creation. Only one active name per room is allowed.

## Verification

Node 24 is required. From the repository root:

```sh
npm install --prefix .work/test-tools --no-save @electric-sql/pglite@0.6.0 playwright@1.62.1
node think-twice/tests/database.cjs
node think-twice/tests/edge.cjs
NODE_PATH="$PWD/.work/test-tools/node_modules" node think-twice/tests/browser.cjs
```

Use system `/usr/bin/chromium`, set `PARTY_BROWSER_PATH`, or install Playwright Chromium. Tests create an isolated PostgreSQL database, execute the actual SQL and Edge handler, and run three independent browsers through complete games. No production game data is used. Existing rooms retain their saved deck; new question formats apply when creating or restarting a game. Screenshots/logs belong in `.work/think-twice/` and are not published.
