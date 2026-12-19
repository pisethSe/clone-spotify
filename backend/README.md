# Sidewave community, playlists, catalog, playback and accounts

## Quick start

The local app uses Flutter and Node 22 or 24. Clip processing needs ffmpeg and ffprobe on PATH, with libx264, libmp3lame and AAC. The test suite generates a WebM fixture with libvpx. The app uses one origin in the browser, so the API can set an HttpOnly session cookie without cross-origin configuration. From the Flutter project root run these commands.

```sh
flutter pub get
flutter build web --no-web-resources-cdn
cd backend
npm ci
npm start
```

Open http://127.0.0.1:8080 and choose **Create account → Continue with email**. On iOS, leave the server running. From the Flutter project root, run `flutter run -d <simulator-id>` on a Mac. The iOS simulator defaults to the same loopback address as the server. Physical iPhones need a reachable HTTPS API.

- The server binds to the loopback interface only. It uses PGlite to run embedded PostgreSQL in `backend/.data`. That directory contains personal data and must stay out of source control. The first run creates tables and indexes. Local accounts and library data persist between runs. The local signing key rotates at each server start, so sign in again after restarting.
- The hosted Floot preview uses its own managed PostgreSQL database and the same account handlers. The preview boundary prevents direct calls from Flutter. The local server does not export, import or replicate any Floot users or data.
- A deployed native build can point at a future published API using `--dart-define=SIDEWAVE_API=https://your-domain.example`. Web deployments must serve or reverse proxy the API on the app origin. Never put a database connection string, API secret or signing key in Dart.
- The local server is a development tool. It does not include Floot’s deployment infrastructure or production request limits. Email recovery requires separate configuration. Use the Floot project for the hosted experience. Never apply `000_local.sql` on Floot. The hosted project already includes 001_feedback.sql and 002_catalog.sql. The catalog migration creates artists, albums and tracks and seeds the eight public samples. Running it again preserves editorial changes.

## What to try

1. Save a release as a guest. Create an account and skip setup or choose your favorite artists. The account starts with its own library.
2. Create a playlist, save an event or episode, rate a podcast or edit the weekly listening goal. In Settings, wait for **Saved to your account**.
3. Sign in with the same account in another browser or simulator attached to the same API. Confirm that the library and playlist order match.
4. Change the same library on both devices without refreshing the second copy. A stale save produces a conflict. In Settings choose the account copy to discard stale changes, or keep the device open while reviewing them.
5. Submit feedback and look for a receipt. Sign out to return to the guest profile. Guests cannot send reports.

## API

All routes start at `/_api`. Authentication requests use the existing Floot SuperJSON format. Library and feedback bodies are plain JSON. The session identifies the account. The optional X-Sidewave-Account header checks that the active session still matches the displayed account.

| Method | Path | Behavior |
| --- | --- | --- |
| GET | /catalog | Public music search. Filter by q, genre, artist, album or track. Pass limit (1–50) and offset (zero based). Follow nextOffset until null. |
| POST | /account/clips/upload | Send binary media as application/octet-stream with a UUID nonce in the query string. Returns a private draft ID. |
| GET | /account/clips | List mine, feed or reports. Use detail with an ID for one accessible clip. |
| GET, HEAD | /account/clips?view=play | Send id and revision to request playable media. A single byte range is supported. |
| POST | /account/clips | Save draft edits, publish, change audience, delete, report or moderate. |
| GET | /account/social | Read one community view. The default page size is 50. |
| POST | /account/social | Apply one authenticated community action in a transaction. |
| GET | /account/shared | List playlists for the signed-in listener. Add ?id= followed by a playlist UUID for members and owner-only pending invitations. |
| POST | /account/shared | Apply one playlist command. The response contains id and revision. Creating an invitation also returns code and expires once. |
| POST | /auth/register_with_password | Register a display name, email and password. Start a session. |
| POST | /auth/login_with_password | Start a session using email and password. |
| GET | /auth/session | Restore the current listener. |
| POST | /auth/logout | End the current session. |
| GET | /account/library | Read the current revision and data. An empty library returns revision 0 and null data. |
| POST | /account/library | Send revision and data. Return the new revision or 409 if another device wrote first. |
| POST | /account/feedback | Send a UUID requestId, category and message. Return 201 and an ID for a new submission or 200 and the original ID for the same retry. |

The versioned JSONB document contains profile, saved releases and ordered playlists. Optional keys include savedEpisodes, savedEvents, history, goal, ratings, queueOrder and playback. queueOrder contains up to 500 unique track IDs. Optional queueSettings contains a source, title, repeat mode (off, all or one) and the original permutation while shuffled. The API rejects mismatched ID sets. An older client changing only queueOrder invalidates stale shuffle settings. playback contains releaseId and positionMs, or null after dismissal. Both fields share the library revision. Omitted optional fields survive older clients. The server limits the request body and validates the document with Zod. A private rating is one value per podcast per listener. Public rating averages are outside this release.

Signed-in Flutter data stays in memory until the app writes to the server. Guest choices use SharedPreferences. iOS stores a session in the Keychain. A browser uses its own HttpOnly cookie. Wait for the saved indicator before closing the app. There is no durable offline queue or live push. Sign-in or manual refresh loads changes from another device. Reports contain text only. Do not submit sensitive details.

## Creator studio

Migration `005_creator.sql` stores normalized MP3 or H.264 MP4 data in a private bytea column. The API checks the authenticated listener before serving bytes. No clip goes into the public preview directory. The local development server persists clips in its configured database. The temporary Cloud test server uses an in-memory database, which resets on restart.

- Upload up to 24 MiB. Keep clips between 0.5 and 90 seconds. The processor allows a small margin for codec padding. The server probes and decodes the content and strips input metadata. Output is limited to 20 MiB. Each account may keep 40 active clips. Retry an interrupted upload with the same bytes and nonce.
- List results are newest first. Pass `before` with the last clip ID or last report ID if more rows are available. The page size is 24. List and detail responses exclude media bytes. Active reports are available only to accounts with the administrator role.
- Send `action`, `id` and the last known `revision` in each JSON write. Both `save` and `publish` take title, caption, art (0–7), sticker, audience, startMs and endMs. Draft saves retain the entire recording. Publishing stores only the selected cut. A concurrent change returns 409 and leaves the newer edit in place.
- Use `audience` with private, followers or community for published clips. Approved follow relationships and blocks are evaluated on each request. The client also revalidates active streams. Existing downloaded bytes cannot be recalled. A cover and sticker are display metadata, separate from the encoded media.
- Use `report` with a supported reason. Reviewers use the open report ID in the report query parameter to inspect evidence, including after the creator restricts the audience. A moderator sends `moderate`, the report ID and a decision of dismiss or remove. Removing media or owner deletion clears stored bytes, visible text, fingerprint and draft fields. A minimal row remains for retry handling and moderation history.

Use a maintained FFmpeg build. Development transcodes use a temporary directory, two concurrent jobs per process and bounded subprocess times. Production needs isolated workers, private object storage with lifecycle rules, quotas and monitoring. Check microphone and camera permission denial, interruption, lock and background transitions, and authenticated streaming on a physical iPhone before release.

## Community

Migration `004_community.sql` adds eight tables. There is no automatic enrollment. A listener receives `me: null` until they submit a profile. The account ID and administrator role come from the authenticated account. Community handles are unique, lowercase and 3–24 letters, numbers or underscores. Email and personal library fields stay out of responses.

| GET view | Parameters |
| --- | --- |
| settings, inbox | Read your profile or conversation list. For more conversations use offset. |
| people | Use mode discover, followers, following, requests or blocked. Search with q. For more listeners use offset. |
| person, chat | Use who with the listener ID. Earlier chat messages use before with the oldest message ID. |
| comments | Use episode with a catalog key such as deep-cut/the-sound-of-an-empty-room. |
| notifications, moderation | Use before with the oldest row ID for more results. Report review requires an administrator. |

POST accepts one JSON object. The [action schema](endpoints/account/social_POST.schema.ts) specifies the fields. Use revision 0 when creating a profile, then the last revision returned by GET. A stale update returns 409. Reuse the original nonce when retrying an uncertain message or comment submission. A changed payload needs a new UUID. Use read for a conversation and seen for the activity feed. Both actions only cover IDs through the submitted boundary.

A new profile requires follower approval, is unlisted and only accepts messages between mutual followers. Both listeners’ message policies apply. Anyone with an exact handle can look up an unlisted listener. A block removes follows and hides both sides of a conversation. It leaves shared playlist roles unchanged. Public replies reference an episode root. Removing a comment clears its body, likes and associated activity. Report evidence is stored separately for administrator review. Only use test data here. Define retention and administrator access policies before production.

## Shared playlists

Startup applies postgres/003_shared_playlists.sql after the catalog. The four new tables contain playlist headers, ordered references to tracks, memberships and invitation digests. The owner lives on the playlist header. Private playlists and shared copies are independent. There is no migration of personal music into a shared playlist without a user action.

Send JSON with the signed-in session and X-Sidewave-Account header. Identity comes from the session. Use the current playlist revision for each change. The version counter here is independent of the account library and playback progress.

| action | Additional fields | Allowed actor |
| --- | --- | --- |
| create | name, releaseIds | Any signed-in listener |
| join | code | A signed-in listener outside that playlist |
| edit | id, revision, name, releaseIds | Owner or editor |
| invite | id, revision, role | Owner |
| revoke | id, revision, inviteId | Owner |
| role | id, revision, member, role | Owner |
| remove | id, revision, member | Owner |
| leave | id, revision | Editor or viewer |
| delete | id, revision | Owner |

The role value is editor or viewer. member is the integer ID in the membership list. A playlist holds at most 100 unique catalog track IDs and a name of at most 60 characters. All writes use a transaction that locks the playlist before checking membership and revision. A stale revision returns 409. Refresh the playlist before retrying. A revoked member gets 404. The app polls open views every ten seconds and also supports manual refresh. Privacy here covers playlist metadata and membership. The demo recordings themselves remain public.

Invitations are transferable to the first signed-in nonmember who redeems the code. The database stores a SHA-256 digest. The original code is returned once, in the invite response. It expires after 24 hours. The owner can revoke an unused invitation. Used invitations are removed in the same transaction as the membership grant. Expired, revoked and used codes return 410. Expired entries are ignored on reads and purged when an owner issues a new invitation. At most 20 pending codes are allowed per playlist. Membership changes take effect immediately at the API. Clients may display their last snapshot until the next refresh.

## Media delivery

Search a title, artist, album or genre, for example with /_api/catalog?q=mare. The response includes album kind, artist biography, duration in milliseconds and a same-origin audio path. For these singles the track ID also serves as the release ID in existing libraries. The catalog lists published tracks only. Flutter fetches the catalog on startup, then uses a debounced query when the listener searches.

On the local server, GET and HEAD for /_cdn/static/<filename>.mp3 use a published database record to locate assets/previews/<track-id>.mp3. A valid single byte range receives 206. An invalid or unsatisfiable range receives 416. Floot serves its existing public samples from the CDN. Changing publication status removes a track from the catalog. A public CDN URL or bundled file may remain playable, so use only audio cleared for public distribution. Commercial recordings need a private media service.

Signed-in listeners save progress approximately every three seconds while playing, on pause and after seeking. Reopening restores a paused track. When one track finishes, the next available track follows the saved order. An older account without these fields starts with the catalog order and no active track. Search text stays on the device as recent search history, though the query is sent to the catalog for matching.

### iOS verification checklist

Connect to a reachable HTTPS API. Play a clip, lock the screen and confirm that the title, artist and progress appear. Pause and seek in Control Center. Try headset controls and skip in both directions. Test an audio interruption, unplug headphones, close the mini player and sign out. Confirm that audio and metadata clear and that a new listener never inherits the old queue. This checklist requires Apple hardware.

## Verification

```sh
# In backend/
npm run check
npm test
# In the Flutter project root
flutter analyze
flutter test
```

The server tests create fresh in-memory PostgreSQL tables. They exercise the same registration, login, session, logout, versioned library, feedback, catalog, media, playlist, community and creator handlers used in the app. They also cover unpublished tracks, range requests, page boundaries and resume data. The test database never connects to Floot. The app's credential and library services are independent of Spotify.


## Phase 6 · Subscriptions

Startup applies `postgres/006_subscriptions.sql`. It adds account bindings, terms, event history and Duo seats. Read [the subscription guide](../docs/subscriptions.md) for the device checklist and Apple configuration. Start with `SIDEWAVE_STORE=Demo npm start` for a local, no-charge walkthrough. Plain `npm start` leaves billing off.

| Route | Behavior |
| --- | --- |
| GET /_api/account/membership | Return the signed-in listener’s plan, billing mode, product identifiers, account token, access dates, Duo invitation and up to 12 personal events. |
| POST /_api/account/membership | Accept a verified transaction using action `verify` with `transaction` containing Apple’s JWS. Use `invite`, `accept` or `leave` with the other community handle to manage Duo. Demo permits `purchase` with plan Individual or Duo, plus `renew`, `cancel`, `refund` and `expire`. |
| POST /_api/apple/notifications | Receive V2 `signedPayload`. Verify the notification, transaction and any renewal information using Apple’s server library. |
| GET or HEAD /_api/account/plus.wav | Return Night Garden to an entitled account. Check each request including byte ranges. No public asset URL exists for this stream. |

The included Apple Root CA G3 public certificate has SHA-256 digest `63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179`. The other eight samples stay public.

## Phase 7 · Offline and shared listening

Startup applies `postgres/007_listening.sql`. Use the [listener walkthrough](../docs/offline-and-rooms.md) with two local accounts. Both endpoints require an existing session, JSON and account binding from the client.

| Endpoint | Actions |
| --- | --- |
| POST /_api/account/devices | Send the installation UUID as `id`. Use `check`, `register` or `rename` with a label, `alerts` with a boolean enabled flag, `grant` or `forget` with a track ID, or `remove`. Removing a device cascades to its download grants. |
| POST /_api/account/rooms | Send `sync` for the current membership and playback snapshot, `create` with a published track, or `join` with the host’s code. Other actions take the room UUID and current revision, except `leave`, which takes only the UUID and action. |

Members can add tracks with `add`. The host may use `select` or `delete` with a zero-based index, `seek` with a position in milliseconds under `ms`, `play`, `pause`, `transfer` with the new host's listener ID or `end`. The API rejects stale edits with 409. Read a fresh snapshot before choosing another edit. Device grants and room state stay outside library sync.

## Phase 8 · Account controls and operations

Startup applies `postgres/008_account_controls.sql`. See [account controls](../docs/account-controls.md) and [release checks](../docs/release.md) for mail configuration, backups, restore, monitoring and the iOS review checklist. Run `npm run check`, `npm test` and `npm run bench` locally.

| Endpoint | Request and response |
| --- | --- |
| POST /_api/account/recovery | Use JSON with action `request` and `email`. For action `reset` also send `code` and `password`. A successful reset revokes all previous sessions. |
| POST /_api/account/privacy | Use a session and matching `X-Sidewave-Account` with JSON containing the current `password`. Action `export` returns JSON. Action `media` requires a clip `id` and returns audio or video bytes. Action `delete` requires `confirmation` equal to `DELETE`. |
| GET /_api/health | Returns readiness for the database with 200 or 503. This does not check the email provider, media processing or Apple services. |


## Phase 12 · Discovery preferences

The listener JSONB document accepts two optional fields through the existing authenticated library endpoints. `hiddenRecommendations` contains up to 500 media IDs, deduplicated by the server. `dailyMix` is null or an object with a local calendar `day` (YYYY-MM-DD) and one to six unique media `ids`. The Flutter client resolves these IDs against the current catalog. No new table or migration is required. The existing revision check prevents stale writes, and old clients can omit both fields. Explicitly send an empty list or null to clear them. See [the listener stories and tests](../docs/phase12.md).

## Phase 13 · Search

The development database now loads pg_trgm. Apply `postgres/009_search.sql` after migration 008 for a separate PostgreSQL development instance. The normalized search documents combine track, artist, genre and album. Publication and metadata triggers update them. Catalog search binds escaped LIKE patterns for each word and retains pagination. Check plans on representative production data before drawing performance conclusions.

The account document accepts the optional boolean `searchPaused` and `searchActivity` containing `enabled` and up to twelve distinct `{id, at}` selections. Use UTC timestamps. Disabled participation requires an empty list. GET `/_api/catalog/trends` returns only IDs for currently published tracks picked by three or more participants in the past seven days. It accepts no query parameters. See [the search guide](../docs/phase13.md) for privacy and manual tests.

## Phase 14 · Playlist organization

The account library accepts an optional `organizer` object in the existing PostgreSQL JSONB document. It uses the library's owner and revision check. No additional database migration is needed.

- `sort` accepts `newest`, `name` or `size`.
- `folders` contains up to 50 unique IDs with names of up to 60 characters.
- `items` contains at most one entry per personal playlist, up to 100. Each item includes its playlist ID and optional folder ID, pinned flag, catalog cover ID and rule. Folders and playlists must exist in the same document.
- `saved`, `recent` and `followed` are live rules. The corresponding stored playlist has an empty track array. The Flutter client resolves matches from the current account and catalog.
- An older client can omit organization. The API preserves settings for surviving playlists, drops deleted references and switches a smart list to manual if a legacy client writes tracks into it. Simultaneous writes still require the same revision. A stale save returns HTTP 409.

Existing library size limits still apply. Use the [library guide](../docs/phase14.md) for development checks.

## Phase 15 · Sound and play statistics

The existing listener document stores two new optional fields. No table migration is needed. The server checks the caller and document revision before writing. Older clients can omit these fields on save.

- `sound` includes `mode` (standard, gapless or crossfade), `fade` (250–2,000 ms) and `bands` (three integer gains from −6 to +6 dB).
- `plays` retains up to 200 sample starts with public release IDs and UTC timestamps. Repeated IDs are meaningful here. The existing `history` collection remains deduplicated. Dates beyond five minutes in the future are rejected.

The server performs no audio mixing. Guest and signed-in playback use the same effects on the device. The sleep timer stays local.

## Phase 16 · Listening parties and activity

The development server applies `postgres/010_party.sql` after migration 009. The migration adds stable room entry IDs, participant votes, timed reactions and invitations, plus a nullable activity start time on community profiles. Existing rooms receive entry IDs on their next successful sync.

- `POST /_api/account/rooms` accepts up to 39 additional public IDs in `upcoming` when creating a room. `vote` takes a room ID and the upcoming entry UUID. `react` takes a room ID and one of `heart`, `fire`, `clap` or `note`. The server limits reactions to one every 600 ms per participant. Neither action advances the queue revision.
- The host can send `moveNext` with an index or `invite` with a playlist name and role (`viewer` or `editor`). Both require the room ID and current revision. The latter saves a queue snapshot and sends a private offer to each connected guest. A pending offer prevents replacing that listener’s invitation. The guest sends `accept` or `decline` with the room ID and offer UUID. The server obtains the role from the invitation and checks the participant, playlist and blocks before granting access. Shared playlist writes use the existing parent lock and revision protocol.
- `POST /_api/account/friend-activity` accepts `{"action":"get"}` or `{"action":"set","enabled":true}` with a signed-in session. Send false to revoke. Visibility requires an active sharing window, a recent published track and accepted relationships both ways. This route returns only name, handle, track ID, title and play time for each match. It never returns room details or the rest of a listener’s history.

See [Phase 16](../docs/phase16.md) for the walkthrough and tests.

## Phase 17 · Notifications and messaging

The development server applies `postgres/011_messaging.sql` after migration 010. It adds optional media to messages, alert categories, category preferences, session-bound registrations and the delivery outbox.

- The existing authenticated social write route accepts an optional `attachment` on a message. A song contains its published ID. A playlist contains its title and 1–100 distinct published track IDs. A party requires a current host and contains the room UUID. The sender nonce covers body, recipient and attachment. A different payload with a reused nonce returns 409.
- An invited listener submits `{"action":"redeem","message":123}` to the room endpoint. The server checks recipient, invitation age, live host, blocks, existing membership and capacity before joining. The room code stays private.
- `GET /_api/account/changes?after=<cursor>` requires a matching X-Sidewave-Account header and a current session. It returns a change hint or times out after seven seconds. Clients reload the authenticated view. The in-memory signal bus is local to one server. Use a shared event bus for instant fan-out across multiple processes.
- `POST /_api/account/notifications` supports get, master, toggle, register and disable. No response returns a device token. Logout and account deletion cascade to the corresponding pending deliveries. The worker skips seen alerts and checks session validity and consent again at delivery. It limits retries to five attempts and discards events older than 15 minutes.

### Apple Push Notification service

Enable the Push Notifications capability for the app identifier, use a matching signed provisioning profile and provide the following on the server through a secret manager.

| Variable | Value |
| --- | --- |
| APNS_TEAM_ID | Apple developer team ID |
| APNS_KEY_ID | Push key ID |
| APNS_PRIVATE_KEY | PKCS#8 signing key from the Apple .p8 file, with actual or escaped newlines |
| APNS_TOPIC | Signed app bundle identifier, currently app.sidewave.sidewave |
| APNS_ENV | sandbox for development or production for distribution |

Keep the key out of Flutter, Floot, version control and the source archive. Restart the development server after configuration. The iOS target uses the development entitlement for Debug and production for Release and Profile. Match the signing profile to the server environment. Use a separate test server and test account for sandbox validation.

On a signed iPhone, open notification settings, allow push, switch the app to the background and send a message from a second test account. Verify a generic alert, tap through to the authenticated inbox and repeat with the app terminated. Disable a category, block a sender and log out to verify that delivery stops in each case. Delivery tests in this project use an injected test transport.

## Discovery preferences in Phase 18

`/_api/account/library` accepts an optional `discovery` object in the listener's revisioned library. Existing installations use the same PostgreSQL JSON document. No new migration or external recommendation service is required. Omitting this field preserves it on older client writes.

- `history` is a boolean controlling the use of listening records in the new feeds. It does not disable logging, account sync or statistics.
- `balance` accepts `balanced`, `fresh` or `familiar`. The `feedback` object maps up to 100 validated track IDs to `more` or `less`.
- `weekly` is null until the listener opens a mix, or a snapshot with a Monday `week` in YYYY-MM-DD format and one to five unique `ids`. Explicit tuning clears the snapshot. The app checks availability and uses the listener’s current local calendar.
- The same listener authorization and conflict handling apply. A stale revision returns HTTP 409. Invalid discovery data is rejected before persisting a new revision. Account export includes the library document. See [Phase 18](../docs/phase18.md) for the browser test.

## Phase 19 · Spoken audio

`/_api/account/library` accepts an optional `spoken` object in the existing revisioned library JSON. The same owner checks, export, removal and conflict controls apply. Existing rows need no database migration. Older clients that omit the field preserve stored data.

- `speed` is one of 0.75, 1, 1.25, 1.5, 1.75 or 2.
- `progress` contains up to 200 unique part IDs in recent-first order. Each item has an `id`, integer `ms` from 0 through 86400000 and boolean `done`.
- `marks` contains up to 100 unique pairs of `id` and `ms`. The client uses whole seconds for bookmarks. `books` contains up to 100 distinct saved book IDs.
- Followed shows and saved episodes use their established library fields. Local audio locations and device download lists stay outside the signed-in document.

The Flutter web build serves short synthetic narration from its asset directory. The current recordings are public demonstration assets, separate from the music device grant service. For a local two-session test see [the listening guide](../docs/phase19.md).

## Phase 20 · Artist catalog and audience

The local server applies `postgres/012_artists.sql` after the messaging migration. It seeds eight albums with two tracks each, release dates and artist verification flags. Reapplying the seed preserves editorial changes. `GET /_api/catalog` includes `releasedOn` and `verified` on its public rows.

`GET /_api/catalog/audience?artist=nova-lane` returns `days` and a nullable `summary`. The summary contains listener and play totals and a list of eligible track IDs with play counts. Only current opt-ins with plays of published tracks in the last 28 days contribute. At least three distinct listeners are required at both artist and track level. Artist totals can therefore exceed the sum of visible tracks. The response carries no listener identifiers. A single fixed window is available. Do not use this development estimate for payments or fraud detection.

The revisioned library accepts optional `artistPrefs` with unique artist IDs in `alerts` (up to 100), unique release IDs in `read` (up to 500), a `wishlist` dictionary (up to 100 product IDs mapped to XS, S, M, L, XL, 2XL or one), and boolean `contribute`. Omission preserves the previous field on updates. Contribution defaults to off. See [the artist guide](../docs/phase20.md) for the user flow and browser checks.

## Phase 21 · Listener mixes and invitations

Migration `013_listener_mixes.sql` adds listener mixes, hearts and recipient-specific playlist invitations. The authenticated `POST /_api/account/mixes` endpoint accepts a discriminated JSON body. See `endpoints/account/mixes.ts` for the full schema.

- `browse` supports `discover`, `following` and `liked` with a query and offset. `detail` checks visibility on every read. Discovery includes only public, listed profiles. Approved follows can grant access outside discovery. Blocks take precedence.
- `publish` requires both the saved mix revision and the profile revision. Only the supplied title and 1–12 distinct published tracks become part of the mix. `unpublish` and `heart` check the mix revision. The server calculates overlap from featured tracks and never reads a private playlist for this operation.
- `friends`, `invite`, `inbox` and `respond` manage direct invitations. The playlist owner selects an eligible mutual friend and a viewer or editor role. Invitations last 24 hours. Either listener can withdraw their consent before acceptance. The server binds acceptance to the recipient and rechecks the relationship under lock. Joining advances the playlist revision. Membership after joining is managed separately in the existing playlist controls.
- Invitations appear inside the app. There is no new push or email delivery. Run the two-listener test in [the Phase 21 guide](../docs/phase21.md) against disposable development data.

