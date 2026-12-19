# Staged Floot update

The Flutter and local Node project runs independently. This folder contains the changes for the existing Sidewave Flutter Preview project, based on the Phase 2 checkpoint. The hosted update was blocked by the daily Floot build limit.

Use the additive migration in backend/postgres/003_shared_playlists.sql on the same database as 002_catalog.sql. Let Floot regenerate its schema helper. The API uses the existing account session, db and user helpers. Keep the hosted database helper and authentication configuration.

Apply phase3.patch to the Floot project using its patch tool after checking for newer changes. The patch creates components/SharedPlaylistsView.tsx and its CSS module, helpers/sharedSession.tsx, and the shared GET and POST handlers and schemas in endpoints/account. It updates pages/_index.tsx. The files were built against the Phase 2 project. The local smoke test used the real account HTTP endpoints with a local browser wrapper for the hosted auth context. No test hooks are included in this patch.

After applying it, check the project types and use two test listeners in Library → Shared playlists. Confirm create, copy, join, edit, role change, invitation cancellation, stale edits, removal and deletion. Confirm guest sign-in and account separation. The portal route is /?tab=library&view=shared. Keep the project in preview until deployment is explicitly requested.

## Phase 4 · Community

Apply Phase 3 first. Use the additive migration `backend/postgres/004_community.sql` on the same hosted database and regenerate the schema. Apply `phase4.patch` with the Floot patch tool after checking for upstream changes. Keep the hosted session helpers and the database configuration. The community update adds the two social endpoints, supporting helpers and the SocialView component. It updates the app router, Settings and the shared error message. The local test session wrapper is excluded.

Type-check the hosted client and server. Verify the listener stories in `docs/community.md` starting at `/?tab=home&panel=messages`. Test in separate signed-in browser profiles. Review report visibility with an existing authorized administrator. Keep these changes in preview. The hosted database and the development database are independent.

## Phase 5 · Creator studio

The current implementation is in Flutter and the Node development API. The hosted project still needs the earlier staged changes and a private storage and media processing service. The Flutter server uses local FFmpeg binaries and PostgreSQL bytea storage. Do not deploy its local session initialization or database bootstrap to Floot. The preview ZIP contains the source, SQL, verification steps and tests. No hosted migration or publication was performed.

## Phase 6 · Membership walkthrough

The hosted development view at `/?tab=home&panel=membership` is a React walkthrough. It shows Free, Individual and Duo with simulated billing, a sample invitation and a demo arrangement. Reload to reset. It sends no Apple orders or listener invitations. Use the Flutter package for account persistence, private streaming, real Duo acceptance between development accounts and the StoreKit client. Follow [the Apple test checklist](../docs/subscriptions.md) before relying on billing.

## Phase 7 · Listening walkthrough

Open `/?tab=library&panel=downloads` to save public clips to browser storage. The sample room is at `/?tab=home&panel=session`. The guest walkthrough keeps its data local to the browser. It uses a sample listener and local alert confirmations. The downloadable Flutter project runs live rooms, authenticated device management and platform permission requests.

## Phase 8 · Account walkthrough

The Floot preview has a separate sample listener at `/__dev/account`. The recovery walkthrough uses filled-in sample values, the download contains sample records, and deleting the demo can be reversed with Restart demo. It makes no requests to the hosted account API. The project files page at `/__dev/phase8` serves the source ZIP and stories through development-only routes. The archive contains the Flutter project and development server. Use those for the end-to-end account flows. No production account migration is included.



## Phase 9

In the private development preview, `/__dev/screens` shows a searchable set of 144 Flutter captures from the 393 × 852 run. Select a section or search by name, route or frame ID. Use swipe or arrow keys to advance. The project and audit downloads are under `/__dev/phase9`. The Flutter application runs independently from the review gallery. Run it with the commands in the main README. No preview token is stored in the project.


## Phases 10 and 11

Open `player.html` after extracting the complete archive, or try `/__dev/player` in the Floot development preview. Select a playlist, swipe artwork, change speed, select shuffle or repeat, or open a track menu in All samples. This companion preview uses browser storage. The interactive Flutter client and API run separately.

To rebuild the offline page, use Node 22 or 24 in the phase10 directory. Install React and React DOM 19, lucide-react 0.477 and esbuild 0.25 locally, then run `node build.cjs`. Do not include node_modules when packaging. The local preview uses relative references to the extracted assets. The hosted page uses its own private sample bundle. The hosted download and layout comparison are at `/__dev/phase11`.

## Phase 12 · Music discovery

The current `player.html` runs the Phase 12 companion demo. The development route is `/__dev/discovery`. Play Daily Mix, save tracks, replay recent samples and use the minus button to hide a suggestion. Open Hidden to restore it. The demo keeps its own guest session. The Flutter project includes artist preferences, album and playlist navigation and private account sync.

The Flutter captures and downloads are at `/__dev/phase12`. To rebuild the standalone demo, use the same dependencies as Phase 10 inside `phase12` and run `node build.cjs` there. The hosted demo reuses the earlier player endpoint for its private audio and image bundle.

## Phase 13 · Search and discovery

The Phase 13 version of `player.html` opens on Search. Its development preview is `/__dev/search` and the Flutter project download and comparison gallery are at `/__dev/phase13`. The demo searches eight short recordings, their artists, genres and two playlists. Use the headphones button to switch from Search to the player on a phone. The separate Flutter project adds account-backed trends, podcasts and personal playlists.

To rebuild this version, use the Phase 10 dependencies in the phase13 folder and run `node build.cjs` there. The Flutter screen comparisons were captured with `test/review.sh`. Frame 14.01 uses example trend data.

## Phase 15 · Now Playing

The current `player.html` opens on Now Playing. Use the library and search controls through the queue icon. The private development views are `/__dev/listen` for the guest player and `/__dev/phase15` for the source download and Flutter comparison gallery.

For a local preview use a loopback HTTP server as described in the main README. The Web Audio mixer fetches the MP3s relative to the HTML file. Browsers may prevent those requests when opening a file directly.

Use the build dependencies described above. From the phase15 directory run `node build-mixer.cjs` and then `node build.cjs`. Edit the mixer in `mixer.ts`. The build inserts the same engine at the end of the React player and emits the Flutter web script. Keep the generated section at the end of the page.
