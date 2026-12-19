# Sidewave backend user stories

## Release 1 · My account and library

As a listener, I want to sign in on a second device and find my music, shows and playlists where I left them. I also want to know when an edit is saved and which information stays on my device.

### 1. Keep my account separate from guest mode

As a guest, I can try the app without an account. When I create an account with a display name, email and password, or sign in, I want my own library. When I sign out the guest's original choices should still be there.

- Support email registration, sign-in, session checks and sign-out. Keep passwords out of local preferences. Use the server session to decide whose data to load.
- Keep guest data local. Do not silently upload guest history or merge one listener's data into another account. Load an existing account before enabling writes.
- Show a clear error if the API is unavailable. Keep guest mode usable. Sign-out resets account views and playback.

### 2. Bring my collection to another device

As a signed-in listener, I can edit my display name and listening preferences, follow artists and shows, save releases, and create, rename, reorder or delete playlists. When I sign in elsewhere I want the same choices and order.

- Keep the existing Floot profile and playlist format. New accounts start with an empty library. Older account records still load.
- Sync episode bookmarks, saved concerts, recently played releases, weekly episode target and personal podcast ratings. A new play moves a release to the front. A new rating replaces the previous one.
- Keep recent search history local. Phase 2 syncs the queue and playhead for signed-in listeners. A guest's saved episodes, concerts and history never become a signed-in listener's defaults.
- Changes on one device appear on the other at sign-in or after refreshing the account.

### 3. Protect edits when connections fail

As a listener using two devices, I want to know if my edits conflict, so I can avoid replacing a newer playlist by mistake.

- Read a revision with each library. A write advances it exactly once or returns a conflict. Do not automatically retry stale revisions.
- Show pending, saving, saved, retry and conflict states. Keep unsaved changes in memory while the app is open. Allow explicit reload of the account copy. Block normal sign-out while a save is pending.
- Reject malformed, excessive or unauthenticated writes. Do not accept a user ID supplied by a client as the account owner.

### 4. Send feedback and know it arrived

As a signed-in listener, I can choose a category and describe a problem. I want a receipt only after the server stores my report. If a request fails I want to keep my draft and retry it.

- Submit text only, up to 1,000 characters. Accept Search, Library, Player or Other. The previous example screenshot must not be represented as an uploaded file.
- Deduplicate retries with a client request ID unique per user. Store a creation time, the submitting account and a receipt ID. Do not expose other reports. Guests are directed to sign in.

### Storage and testing plan

Reuse Floot's existing users, sessions and versioned PostgreSQL library. Extend the listener document with optional fields. Preserve them when older clients write. Use a separate feedback table for independent reports. The Floot preview stays private. Use a local development API with the same account and library contract and a separate embedded PostgreSQL database (PGlite) to exercise Flutter before deployment. No automatic copying occurs between development and hosted data.

Verify legacy reads, independent listeners, write conflicts, retries, duplicate submissions, sign-out, browser interactions, and the Flutter build. Test data belongs in disposable local databases.

## Release 2 · Find and resume music

As a listener, I can search for an artist, album, title or genre, play a sample, arrange my queue and return to a paused track without it playing unexpectedly.

- Read artists, albums and published tracks from the catalog. Support pages of results, optional filters and accent-insensitive search for the seeded artists.
- Show a duration for each demo. Use byte-range HTTP audio and display a retry action if a clip fails. Keep demo browsing available in Flutter if the catalog service is unreachable.
- Restore the current track by ID, ignore removed tracks in the queue and append new releases. Keep temporarily unavailable playlist entries when editing the visible tracks.
- Remember a guest's position on the device. Save a signed-in listener's queue and progress with the library revision. Close preview clears the saved track. Reopening never starts playback automatically.
- Connect play, pause, seek, previous, next and stop to iOS system controls. Hardware checks remain open. The eight samples are public. Commercial recordings require separate licensing.

## Release 3 · Collaborative playlists

As a playlist owner, I can create a shared playlist or copy a private one, choose a role and invite another listener. As an editor I can update tracks and order without overwriting a newer edit. As a viewer I can listen and leave. Read the [collaboration scenarios](shared-playlists.md) for acceptance criteria.

## Release 4 · Community

As a listener I can decide who follows and messages me, discuss episodes and report or block another listener. As an administrator I can review reports and remove reported comments. Verify the [community stories](community.md) with multiple accounts, including a third listener who cannot read someone else’s chat.

## Release 5 · Creator tools

I can upload a private draft, resume editing, publish a trimmed clip, restrict playback or delete it. A community member can report an eligible recording. An administrator can review the report and remove the media. The [creator stories](creator-tools.md) define permission changes and playback checks.

## Release 6 · Subscriptions

As a listener, I can choose a plan, see renewal and cancellation status, restore on a second device, share Duo with another consenting account and listen to a protected original. The [subscription stories](subscriptions.md) detail the account, playback and Apple sandbox checks. The Apple device checks remain open.

## Release 7 · Offline and shared listening

I can save an eligible preview on my device for a trip, opt in to download alerts, remove a device, start a room or join with a code. I can add music and follow the shared playback position. The host can hand over controls, and the session recovers from a short disconnect. See [stories and checks](offline-and-rooms.md).

## Later releases

| Story | Backend work and acceptance criteria |
| --- | --- |
| As a listener I can stream full licensed recordings. | Import licensed metadata and media and check entitlement before streaming. Confirm that unavailable releases fail gracefully. |

The development app now supports recovery, export and deletion. See [Phase 8](account-controls.md) for the listener stories and [release checks](release.md) for the remaining production work.

