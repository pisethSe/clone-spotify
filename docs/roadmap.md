# Sidewave delivery roadmap

The current UI covers the planned flows with a fictional music catalog. The following phases replace simulations with services. Features in later phases remain prototypes until their acceptance checks pass.

| Phase | Listener story | Deliverables and checks |
| --- | --- | --- |
| 1 · Accounts and library | I can sign in on a second device and find my own collection. | Email accounts, profiles, bookmarks, ordered playlists, history, ratings and feedback. Verify guest isolation and stale edit protection. |
| 2 · Catalog and playback | I can find a release, stream it and pick up where I paused. | PostgreSQL catalog, paginated browse and search, media delivery, queue order, progress, skip controls and iOS media sessions. Test the eight original samples. Verify lock screen, headset and background behavior on a physical iPhone before release. |
| 3 · Playlist collaboration | I can invite someone to edit one playlist. | Move shared playlists into separate tables with owner, editor and viewer memberships. Add expiring invitations, revision checks, ordered edits, access revocation and cross-account tests. |
| 4 · Community | I can follow, message, comment and block another listener. | Private profiles, consent, inbox membership, live replies, moderation queues, blocking and reporting. Test permission boundaries. |
| 5 · Creator tools | I can record, publish, restrict and remove a clip. | Capture permissions, private storage, upload validation, processing, review, audience controls and deletion. Verify playback after permissions change. |
| 6 · Subscriptions | I can purchase, restore and cancel a plan. | StoreKit, signed transaction verification, renewals and refunds, account entitlements and server-side media authorization. Test in the Apple sandbox. |
| 7 · Offline and shared listening | I can download eligible media or join a listening session. | Device registration, download rights and expiry, notification consent, synchronized room queues and playback, host transfer and disconnect recovery. |
| 8 · Account controls and launch | I can recover, export and delete my account. | Recovery delivery, deletion and retention jobs, backup restoration, monitoring, accessibility checks, physical device QA, App Store review and production deployment. |

## Phase 21 · Social listening

I can feature my favorite songs on my profile, discover people who chose the same tracks and make an independent playlist with a friend. The [social listening guide](phase21.md) covers audience controls, direct invitations, playback and cross-account checks.

## Phase 20 · Advanced artist experience

I can follow an artist’s releases, play an album, keep a copy of their playlist, save concert dates and merch, and review my listening. The [artist guide](phase20.md) explains how in-app alerts, account sync and opt-in audience counts work.

## Phase 19 · Podcasts and audiobooks

I can discover and follow a show, listen to an episode, continue a book across devices or save a chapter on my phone. The [listening guide](phase19.md) covers the samples, player, bookmarks, download storage and tests.

## Phase 18 · Music discovery and personalization

I can hear a weekly mix, start radio from a song or artist, browse moods and genres, see why songs appear, and change what influences recommendations. See the [discovery guide](phase18.md) for the order, privacy controls and sync checks.

## Phase 17 · Notifications and messaging

I can share music, see replies and read receipts, invite another listener to a session and control activity alerts. The [messaging guide](phase17.md) covers account access, device registration and release checks.

## Phase 16 · Social and collaborative listening

I can host from a playlist, react, vote, promote a track, share the finished queue with listeners and choose whether mutual friends can see my latest song. The [party guide](phase16.md) covers both the signed-in app and the guest preview.

## Phase 15 · Audio player and listening experience

I can seek by a timed line, adjust the sound and transitions, stop after the current track and see what I replay. The [listening guide](phase15.md) describes the bundled tracks, the separate browser demo and the remaining physical device checks.

## Phase 14 · Advanced library and playlist management

I can pin and organize playlists, choose a cover, keep a playlist updated automatically and edit tracks in groups. My organization follows my account when I refresh on another device. See the [library guide](phase14.md) for the three rules and verification steps.

## Phase 13 · Search and discovery

As a listener, I can search by name or genre, filter my music and podcasts, open a mood mix and control my history. The [search guide](phase13.md) covers personalized ordering, album and playlist filtering, search suggestions, opt-in trends and catalog indexing. Production traffic and physical iPhone checks remain open.

## Phase 12 · Personalized music discovery

As a listener, I can replay recent tracks, hear a mix that changes each day and hide unwanted suggestions. [Discovery guide](phase12.md) covers the Flutter app, saved selection, account sync, the Floot guest demo and verification. Personalization currently uses explicit ranking rules and the demo catalog.

## Phase 11 · iPhone layout and accessibility

As a listener using larger text, I can navigate setup with the keyboard open and reach the player controls on a small screen. [Layout review](phase11.md) covers safe areas, enlarged text, labels, tap targets and reduced motion. Physical iPhone and VoiceOver checks remain open.

## Phase 10 · Playback and queue

As a listener, I can play the playlist I selected, shuffle, repeat and manage upcoming tracks. [Playback guide](phase10.md) covers guest and account restoration, the Flutter web audio test and the limited browser demo.

## Phase 9 · Flutter screen review

As a new listener, I can choose artists and shows, start and save a mix from Home and control playback while browsing. The [screen audit](phase9.md) lists the 144 indexed states, their Flutter routes and the checks at three viewport sizes. The capture job now checks for missing states, duplicate renders and incorrect dimensions. The January archive comparison and iPhone device checks remain open.

## Phase 8 status

The Flutter client and development API implement password reset, private data export and confirmed deletion. Local checks cover restore with subsequent deletions, request metrics and compact layouts. See [Account controls](account-controls.md) and [Release checks](release.md). Live email delivery, managed backups, production alerts, device QA, signed distribution, App Review and deployment remain open.

## Phase 7 status

Flutter and the development API support device registration, local download notifications, verified offline files and shared playback with a collaborative queue, host transfer and disconnect recovery. See [offline-and-rooms.md](offline-and-rooms.md). The automated checks include offline web playback and two independent browser accounts. iPhone notification delivery and physical-device playback still need verification.

## Phase 6 status

The Flutter and API code includes a StoreKit 2 client, Apple signed transaction and notification checks, account entitlements, Duo invitation acceptance and a protected track. See [subscriptions.md](subscriptions.md) for the stories, demo and Apple test checklist. Local tests cover simulated purchases and browser playback. A signed iOS build, App Store Connect configuration, sandbox purchases and live notifications remain open.

## Phase 5 status

The Flutter client and development API support audio and video capture, imports, private drafts, resumed edits, server-side transcoding and trimming, audience changes, playback, reports and takedowns. See [creator-tools.md](creator-tools.md). Browser checks use simulated microphone and camera hardware. Verify real iOS devices, production storage, isolated media workers and hosted integration before launch.

## Phase 4 status

Community features are implemented in Flutter and the development API. The [community stories](community.md) cover the opt-in profile, follows, private conversations, episode discussions, activity and moderation. The web clients use polling for updates. The Floot client and migration are staged for hosted integration. Device push delivery and physical iPhone testing remain open.

## Phase 3 status

The Flutter and development API implementations support owner, editor and viewer roles, one-time invitations, track order, conflict detection and revocation. See [shared-playlists.md](shared-playlists.md). The matching Floot changes and SQL migration are staged separately. Hosted integration and hardware checks remain open.

## Phase 2 acceptance criteria

- Browse the available catalog and search for a title, artist, album or genre. Accents and capitalization should not hide results.
- Follow the next page without duplicating tracks. A withdrawn track must disappear from discovery. Return an explicit unavailable state on a playback failure.
- Play the eight demo recordings over HTTP. Seeking must work without downloading an entire recording first. On a failed catalog connection use the bundled demo library.
- Reorder the queue, pause a track, reload and continue from the saved position without automatic playback. Keep guest state separate from account state. When an account copy is refreshed, use its order and progress.
- Use the system media session on iOS. Verify app controls in automated tests and check background playback and lock-screen controls on physical hardware.

## Release boundaries

The existing recordings are original demo clips, each about five to eight seconds long. They are public samples. Full commercial releases require source rights, private storage, an authenticated playback grant, and delivery with expiring URLs. The preview does not grant Spotify streaming access. The Phase 7 offline grants apply only to public samples.

