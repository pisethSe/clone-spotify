# Sidewave feature walkthroughs

[Back to the project overview](../README.md)

Sidewave is a Flutter 3.50.1 and Dart 3.14 music app prototype. [Phase 21](phase21.md) adds listener mixes, discovery by shared songs, friend activity playback and direct invitations to collaborative playlists. [Phase 20](phase20.md) adds artist profiles, albums, curated playlists, tour links, a merch wishlist, in-app release alerts and opt-in listening stats. [Phase 19](phase19.md) adds narrated podcast samples, two original short audiobooks, bookmarks, offline copies and cross-device progress. [Phase 18](phase18.md) adds Discover Weekly, radio by song, artist and genre, mood mixes and private feedback. [Phase 17](phase17.md) adds live conversation updates, read receipts, media sharing, addressed party invitations, category controls and optional iOS push. [Phase 16](phase16.md) adds live reactions, votes for upcoming tracks, invitations to save a session queue and optional activity sharing between mutual friends. [Phase 15](phase15.md) adds timed demo lyrics, continuous playback, crossfade, EQ, new sleep timer options and listening charts. [Phase 14](phase14.md) adds folders, pins, smart playlists, bulk track editing, cover selection and account sync. [Phase 13](phase13.md) adds search suggestions, mood mixes, album and playlist results, history controls and opt-in search trends. [Phase 12](phase12.md) adds a personalized Home, Daily Mix, recent plays and recommendation controls. Phase 10 brings playlist playback, shuffle, repeat and persistent queue controls. Phase 11 improves small screens, large text, keyboard access and player accessibility. See the [playback guide](phase10.md) and the [layout review](phase11.md). The catalog combines a fictional demo collection with streaming previews from real artists. Guest data stays on the device. Signed-in listeners can sync their profile, music, podcasts, concert bookmarks, ratings, weekly goal, play history, queue order and resume position. Read the [roadmap](roadmap.md), [user stories](backend-stories.md) and [server guide](../backend/README.md) for the current scope.

## On rotation

Open **Home → On rotation** to browse 60 songs or tap the green shuffle button to play them in a new order. Tap a cover to play from that song. Long-press a cover to open the release. Use the options next to a track to save it, play it next or hide it from recommendations.

The collection includes The Weeknd, Justin Bieber, Cigarettes After Sex, Billie Eilish, The Neighbourhood, SZA, Lana Del Rey, Bruno Mars, Joji, Dua Lipa, Arctic Monkeys and Frank Ocean. Searching for “The Weekend” also finds The Weeknd.

The app streams approximately 30 seconds per song directly from Apple. Previews provided courtesy of iTunes. Use **Full song on Apple Music** on a release or in Now Playing to open the corresponding song. Playback there depends on your region and Apple Music access. Previews require an internet connection and can change or become unavailable. Saving a song retains its ID in your library. Downloads are limited to Sidewave’s bundled recordings.

Both the API and Flutter use `assets/catalog/music.json`. Keep that directory alongside `backend` when running the server. Restart the server and rebuild the Flutter client when updating the catalog. The app fetches Apple audio and artwork when needed. The screenshots in this repository show how the artwork appears in the player.

Run `flutter test test/music_previews_test.dart` for the catalog, search, shuffle and library tests. With the local server running and Playwright and Chromium installed, run `node test/browser/music_previews.cjs` for live streaming checks. Set `CHROMIUM_PATH` if using a system browser.

## Personal player

[Player guide](personal-player.md) covers the pull-down player, expandable queue, track reordering, music speed and iOS audio output. Guest mode works with local tracks. Sign in to keep your player preferences across devices.

## Run

Use Flutter 3.50.1, Node 22 or 24 and FFmpeg with ffprobe, libmp3lame, libx264 and AAC on the server. The video conversion test also uses libvpx. On macOS, Homebrew provides FFmpeg through `brew install ffmpeg`. Check that `ffmpeg -version` and `ffprobe -version` work in the shell that starts the backend.

```sh
flutter pub get
flutter build web --no-web-resources-cdn
cd backend
npm ci
npm start
```

Open http://127.0.0.1:8080 in your browser. Use Node 22 or 24. The server includes its own development PostgreSQL database. Restart the server after changing server code. Rebuild Flutter web after changing Dart files. The guest UI also works with `flutter run -d chrome`, without account services.

For iOS, leave the server running, open an iOS simulator on a Mac with Xcode installed and select it with
`flutter devices` and `flutter run -d <device-id>`.

## Try Phase 21

- Open **Home → Listener mixes** or `/#/home/listeners/discover` after signing in. Feature a mix, play another listener’s selection and invite a friend to a shared copy. The [social listening guide](phase21.md) explains visibility, editing and testing across accounts.
- For the standalone guest demo, run `python3 -m http.server 8957 --bind 127.0.0.1` from the extracted project and open http://127.0.0.1:8957/floot/socialmix.html.

## Try Phase 20

- In Search open **Nova Lane**. Play **Past Midnight**, save **Soft lights**, browse the tour dates, save a shirt size and turn on release alerts. Open **Stats** to review your recent listening.
- For another browser session, sign in with the same account after the first device finishes saving. The [artist guide](phase20.md) explains the privacy controls and the guest demo.
- To run the standalone guest demo, serve the extracted project with `python3 -m http.server 8957 --bind 127.0.0.1` and open http://127.0.0.1:8957/floot/artist.html.

## Try Phase 19

- Open **Home → Podcasts → Podcasts & audiobooks** or **Library → Podcasts & audiobooks**. On compact displays the Library shortcut follows saved releases. Choose a show, follow it, then open **Following**. Tap an episode to open its player. Existing episode details also have a Listen button.
- Choose **The Last Ferry** to play a chapter, save a timestamp and try the end-of-chapter timer. See [Podcasts and audiobooks](phase19.md) for downloads, sync and tests.
- For a browser-only guest demo, run `python3 -m http.server 8957 --bind 127.0.0.1` from the project root and open http://127.0.0.1:8957/floot/spoken.html. The full Flutter app handles signed-in sync and downloads.

## Try Phase 18

- Open **Home → Discover Weekly & radio**. Tap the mix, play it and save it as a playlist. On a song or artist page, use the radio button for a station.
- Choose a song’s options to give feedback. Open **Tune recommendations** to change the balance of familiar and new music or exclude plays. See the [discovery guide](phase18.md) for sync checks and catalog limits.
- For a separate guest preview, serve the extracted project with `python3 -m http.server 8957 --bind 127.0.0.1` and visit http://127.0.0.1:8957/floot/radio.html.

## Try Phase 17

- Open **Home → Messages** and set up a community profile in two separate accounts. Become mutual followers to chat with the default settings. Tap the plus button in a conversation to share a song or a playlist. From the bell, open **Notification settings** to manage activity.
- As a listening host, open **Listeners → Invite via Messages** and select a recent conversation. Follow the [messaging guide](phase17.md) for the two-account test and iOS setup.
- For the local guest demo, run `python3 -m http.server 8957 --bind 127.0.0.1` from the extracted project and open http://127.0.0.1:8957/floot/messages.html in two tabs. Switch one tab to Uma. Guest data stays in that browser.

## Try Phase 16

- Run the server above. Open two browser profiles and sign in with different accounts. Go to **Recently played → Friend activity → Open session** or **Settings → Listening devices → Listen together**.
- Start a session, copy the ten-character code and join from the other account. Vote in **Queue**, react in **Playing** and use **Listeners → Save and invite** to share a copy of the queue. Open [the walkthrough](phase16.md) for the activity privacy controls.
- For the browser-only companion, serve the extracted project with `python3 -m http.server 8957 --bind 127.0.0.1` and open http://127.0.0.1:8957/floot/party.html in two tabs. Choose **Try another role** in the second tab. Both tabs share one sample session in browser storage.

## Try Phase 15

- Play a track and open Now Playing. Tap the microphone for timed demo lyrics or the sliders for sound settings. Choose **Gapless** or **Crossfade** and try **Bass boost**. The moon opens the sleep timer.
- Open **Listening stats** from the player or the chart icon in Recently played. The chart counts repeated sample starts separately.
- The Floot companion opens on the player. On a phone the queue icon opens discovery, library and queue controls. To test effects locally, serve the project directory with `python3 -m http.server 8957 --bind 127.0.0.1` and visit http://127.0.0.1:8957/floot/player.html.
- The [listening guide](phase15.md) covers implementation, limitations, tests and the remaining physical iPhone checks.

## Try Phase 14

- Open **Library** and tap the folder icon beside **Playlists**. Search by track or artist, combine a folder with a filter, and sort within the pinned and regular groups.
- Choose **Smart playlist** to preview a rule. Save tracks or follow artists to change its contents. Open a playlist and tap the folder icon for its cover, pin and folder settings. The checklist button opens bulk editing.
- For the guest demo, serve the project directory on loopback with `python3 -m http.server 8957 --bind 127.0.0.1` and visit http://127.0.0.1:8957/floot/player.html. The Flutter app and the browser companion keep separate libraries.
- The [library guide](phase14.md) covers sync, limits and tests.

## Try Phase 13

- Open Search. Type **gla**, select **Glass Hours** and try play and save. Filter by Albums, open a single and return to the results. Try **mare sol** and the Artists filter.
- Play the Focus mix or save it as a playlist. Open Recent searches to pause saving terms or manage contributions to trending searches.
- See the [search guide](phase13.md) for privacy, catalog indexing, browser tests and the distinction between the Flutter app and the guest demo.

## Try Phase 12

- Open **Home → Daily Mix**. Start a sample and save the mix as a playlist. Return to Home to replay a track or open **Recently played → See all**.
- Open a suggested song’s menu and select **Hide recommendation**. Use **Undo** or the sliders icon on Home to bring it back. See [the discovery guide](phase12.md) for ranking, account sync and verification.
- For a separate guest browser demo, extract the full ZIP and open `floot/player.html`. Use the queue button and choose **For you** to play Daily Mix and try saving and hiding tracks.

## Try Phases 10 and 11

- For a quick player demo, extract the full ZIP and open `floot/player.html`. It uses the eight audio samples and artwork in the assets directory. The preview has a separate browser queue.
- In Flutter, start a mix or playlist, open Now Playing and try shuffle, repeat and swiping the cover. Use a track’s menu to play it next. Open the queue to move, remove or restore a track. See [Phase 10](phase10.md).
- Increase iOS text size and try setup and the player. [Phase 11](phase11.md) includes comparison images, keyboard tests and the procedure for validating the screen index.

## Try Phase 9

1. Start as a guest. Search and select artists, choose a podcast and review your mix. The quick demo also runs with `flutter run -d chrome` after `flutter pub get`.
2. In Home, tap a mix under **Artist mixes**. Try **Play mix**, then **Save as playlist**. Swipe the mini player left, right and up. Use **Create** to start another playlist and **Premium** to open the plan choices.
3. For the indexed screens, follow the [capture instructions](phase9.md). The private Floot gallery presents the 393 × 852 Flutter captures. See [art and font credits](artwork.md) for the demonstration catalog.

## Try Phase 8

- From **Sign in → Forgot password?**, request a code. Email delivery requires server configuration. See [Account controls](account-controls.md) for the setup and behavior when mail is disabled.
- With a disposable development account, try **Settings → Account and privacy**. Export JSON, review any available creator files, and test both exits from the delete confirmation. Permanent deletion removes this development account and its active sessions.
- See [Release checks](release.md) for the backup drill, performance smoke test, monitoring, iOS checklist and open production work. The Floot preview is a separate sample walkthrough.

## Try Phase 7

- Sign in and open **Library → Downloads**. Download a preview, open **Saved music**, disconnect the network and play it. The app checks the downloaded bytes and honors a renewable seven-day grant. Keep the web app loaded while offline.
- Open **Settings → Listening devices** to manage installations and opt in to local download notifications.
- Under **Listening devices → Listen together**, start a session. Sign into a different account in a second browser profile and choose **Join with code**. Add music from either account. The host controls playback and can transfer hosting.
- Read [Offline and shared listening](offline-and-rooms.md) for reconnect timing, limits and remaining iPhone checks. Floot provides a separate guest walkthrough with a sample listener.

## Try membership

To enable no-charge subscriptions, start the backend with `SIDEWAVE_STORE=Demo npm start` in place of `npm start`. Sign in and open **Settings → Membership → Compare plans**. Try Individual, play Night Garden and simulate renewal, expiry or refund. To test Duo, create a community profile in each of two accounts and invite the second listener by handle. Open Membership on the second account and accept.

Purchases are disabled by default. The [subscription guide](subscriptions.md) describes StoreKit configuration and remaining Apple device checks. The Floot walkthrough uses separate session-only data.

## Try Creator studio

1. Sign in with an email account. In **Settings → Creator studio → Record or import**, choose **Audio**, **Video** or **Choose a file**. You can import an MP3 from `assets/previews`. In a browser, camera and microphone use requires HTTPS or a loopback address. The guest editor remains a simulation.
2. Record up to 90 seconds or import up to 24 MB. Preview your take. **Save private draft** uploads the recording and opens an editor. Your private studio can hold 40 clips.
3. Drag the trim handles, choose **Style clip**, select cover art and a sticker, and open **Review clip** to add a title and caption. The save icon preserves edits without sharing anything. Reopen a draft from **My clips** to continue.
4. Choose **Only me** (default), **Followers only** or **Community**. A community profile is required to share. Review the audience before confirming **Publish clip**. Publishing discards unselected media.
5. On a second account with a community profile, open **Creator studio → Community** to play eligible clips or report one. For restricted clips, first request to follow the creator and have them approve.
6. The creator can change **Who can listen?** or delete the clip. Try changing the audience to **Only me** while the other account is playing. A new request will fail immediately. Active playback rechecks every four seconds.

See the [creator stories](creator-tools.md) and [server guide](../backend/README.md). This development build stores media in PostgreSQL. Use test recordings only. No media is sent to Spotify or Floot.

## Try the community

1. Sign in with an email account and open **Home → Messages**. Choose your community name and a unique handle. Choose **Create community profile**. Guest screens use sample conversations.
2. In a separate browser profile, create a second test account and a community profile. In **Find listeners** search for the first listener’s exact handle. Tap **Request to follow**.
3. On the first account, open **Messages → Follow requests** and approve. Follow the second listener back and have them approve. The default messaging setting requires both listeners to follow each other.
4. Open **Message** on a listener profile. Type a message, switch accounts and reply. A chat checks for updates every four seconds. Use **Refresh** to check immediately.
5. Open a podcast episode and select **Comments**. Reply or tap the heart. The sender can delete their own comment. All signed-in community members can see episode comments, subject to blocks.
6. Use the bell in Messages to review in-app activity. **Settings → Community profile** controls discovery, privacy, messages and notifications. Open another listener’s profile menu to report or block them.

Read the [community stories](community.md) for privacy defaults, administrator review and the boundaries of blocking. Use fictional data in the development build.

## Try a shared playlist

1. Sign in with an email account and open **Library → Shared playlists**. On a short screen use the group icon in the Library toolbar. Guests can sign in from this page.
2. Tap **Create** or choose a private playlist to copy. Add tracks, then select **Invite → Editor** or **Invite → Viewer**. Copy the one-time code before closing the dialog.
3. Use a separate browser profile and a different account on the same server. Open **Library → Shared playlists → Join** and paste the code. Each invitation works once and expires after 24 hours.
4. In the editor account, open a track’s options to move it up or down. The owner can refresh to see the new order or wait for the next 10-second refresh. The owner can change roles or remove access beside a member’s name.
5. Open the same playlist on both devices. Save a rename on one while the second has its rename dialog open. A stale save on the second device reloads the playlist and asks you to review the latest version before retrying.

The [collaboration stories](shared-playlists.md) and [API guide](../backend/README.md) describe permission and revision rules. The Flutter build uses its own API. The Floot changes are staged in floot/ for the hosted project. Its database and local development data are independent.

## Verify

```sh
flutter analyze
flutter test
flutter build web
```

First launch shows the Sidewave splash screen and opens Welcome, followed by an optional tour, a local profile or
guest entry, and the artist and podcast pickers. Returning listeners open Home.
Settings lets them edit their profile, change listening preferences, and skip
the setup animation. The Home, Search, and Library tabs use an
indexed-stack router to retain each tab’s state. Home and release details can
play 24 Sidewave recordings and 60 Apple previews. If the catalog server cannot be reached on startup, Flutter loads its local track list. The Sidewave recordings can play offline. Tap a title in the mini player to open Now Playing,
seek within a clip, or choose another sample from the preview queue. The mini
player stays available across the three tabs. The iOS target includes an audio background mode and media-session controls. Verify them on a physical iPhone before release. Full-length licensed music is outside this build.

### Try playback

1. Start the combined server, then open http://127.0.0.1:8080/#/home/release/violet-skies in a guest browser.
2. Play the sample. Tap the mini player, seek, pause and reload. The track should return paused near the point where you left it.
3. Edit the queue. Resume playback and wait for the next clip. Use Close preview to clear the bookmark.
4. Search for “mare” and check that Maré Sol and Soft Tides appear. Sign in separately to try saving a queue on an account. Wait for the saved indicator before reloading.

## Discovery and playlist controls

- From Search, open Browse artists. Follow with the plus button or open a
  profile to find Similar artists. The recommendations come from the demo
  catalog. Use the share button on an artist or podcast page to copy details.
  Web builds also provide a link to the item.
- Search for a release, genre, artist, show, host, or episode. The filter
  buttons narrow the matches. The clock opens Recent searches. Submitting a
  term or opening a result saves it on this device. The list holds the last
  12 distinct terms, with options to remove individual searches or clear all.
- In Library, use See all beside Saved releases to search and sort the list.
  Sorting changes the view without changing the order in which items were saved.
- Open a playlist and tap the search icon to filter its contents. Add samples
  supports search and the Saved and Selected filters. Under Playlist options,
  Edit playlist lets you rename the playlist, drag samples or use the arrows
  to reorder them, and remove samples. Back leaves the draft unsaved. Reset
  restores the original list and title. Save changes commits both together.

Useful Flutter web routes include `/#/search/artists`,
`/#/home/artist/nova-lane/similar`, `/#/search?q=lena%20vale`,
`/#/search/recent`, and `/#/library/saved`.

## Live events

Choose **Live events** in the Search header. Pick a city, filter by month
or choose **Following** to see shows from artists you follow. Open the poster
or any listing to see the time, venue, lineup and share control. The bookmark
in the header opens saved concerts grouped by month. An artist’s **Tour
dates** button shows concerts across all three cities.

These concert listings and neighborhood diagrams are illustrative. No ticket
purchase, device location, or external mapping service is involved. Signed-in listeners can sync saved event IDs. Flutter web uses these routes.

| Screen | Example |
| --- | --- |
| Live events | `/#/search/events` |
| Details | `/#/search/events/nova-echo` |
| Saved events | `/#/search/events/saved` |
| Venue | `/#/search/events/venue/echo` |
| Tour dates | `/#/search/events/tour/nova-lane` |

See the [full screen index](screens.md) for the Figma sections and design status.

## Messages, membership and creation

The [interaction guide](remaining-flows.md) covers the final 36 frames.
These sample routes work in Flutter web after the host name.

| Start here | Example | Try it |
| --- | --- | --- |
| Home → Messages | `/#/home/messages` | Create a handle or try a sample conversation as a guest. |
| Podcast comments | `/#/comments` | Like, reply, report or delete your own comment. |
| Membership | `/#/membership` | Compare plans, restore, review history or share Duo. |
| Listening activity | `/#/activity` | Switch time periods or edit the weekly goal. |
| Artist story | `/#/story` | Advance to the live session and seek in the player. |
| Creator studio | `/#/studio` | Sign in to manage recordings. Guests can try the sample editor. |
| Discovery | `/#/ask` | Ask for jazz and open a result. |
| Calendar | `/#/calendar` | Choose an event date and open the venue. |
| Listening together | `/#/devices` | Register a device and start or join a listening room. |

These flows demonstrate the interface with fictional people, prices, devices,
and media. Signed-in messages and comments are stored in the development database. Personal ratings sync with your account. Signed-in feedback is stored on the connected server and returns a receipt. Guests can try simulated membership, downloads and device controls. Signed-in listeners can use the real downloads and room API. Widgets and calendar changes remain simulated. Ask Sidewave searches the bundled catalog.
Sidewave uses its own email sign-in. The sample screens need no Spotify login, camera, microphone, or payment details. Simulated actions may reset when a screen closes or the app restarts.
