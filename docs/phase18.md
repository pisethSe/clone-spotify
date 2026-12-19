# Phase 18 · Music discovery and personalization

## Listener stories

- I can open Discover Weekly, play the mix in order and keep that order through repeat listens until the next local Monday.
- I can start radio from a song or artist, explore related music and ask for another selection. I can save an order I like as my own playlist.
- I can browse moods and genres, find songs and artists with an explanation for each suggestion, and open their releases.
- I can ask for more or less of a sound, hide a recommendation, undo feedback or exclude plays from personalization. My choices stay private to my account or local guest profile.

## Try it in Flutter

1. Run the project using the root README. From Home, tap **Discover Weekly & radio** below Daily Mix. In **Made for you**, open the weekly cover and tap play. Use **Open queue** to inspect playback. Tap the playlist icon to save a copy in Library.
2. Open **Songs for you** for an explanation under each track. Choose a song menu to start **Song radio** or **Artist radio**, open the original release, save the song or change the recommendation. Radio is also available on release and artist pages.
3. On a station with several choices, use **New selection** to rotate the order. A song or artist station keeps its starting track. Tap play to replace the current queue with the new selection. The mood stations stay within the selected styles. Genre radio starts with the requested genre, then branches out.
4. Choose **More like this** or **Less like this**. Use **Undo** to reverse it, or remove an individual vote under **Tune recommendations**. Less reduces the ranking. **Hide recommendation** filters the song from suggestions, including Daily Mix, while keeping the song in Library. Use the hidden songs button to restore it.
5. Try **More discovery** or **More familiar**. Turn off **Use listening history** to ignore play records for these new stations and weekly picks. This keeps saved songs, followed artists and explicit feedback active. The switch has no effect on playback logging, statistics or the earlier Daily Mix. **Reset preferences** clears votes and restores balanced ranking with history enabled. Hidden songs stay hidden.
6. To check account sync, wait for the library save, then sign in to the same account in a second browser profile. Reopen the weekly mix and review the order and feedback. Simultaneous edits use the existing library conflict controls.

## How selections work

Flutter scores the available catalog on the listener’s device. It compares artist, genre and shared mood membership with songs the listener saved, played or rated in these feeds. The most recent seven days count more than older plays. The history window covers today and the previous 27 local days, using the latest 200 plays plus missing songs from Recently played. A per-song cap limits the influence of repeats. A new listener gets a rotating selection without needing to play anything first.

Discover Weekly chooses up to five distinct available songs and reserves room for unfamiliar tracks. Opening the mix pins the IDs in the listener library until the next local Monday. Replays leave that order intact. A feedback or preference change rebuilds the selection, and missing or hidden songs are replaced when possible. With only eight original sample recordings, songs may recur between weeks. Radio plays up to six songs per selection. It uses the existing player, queue and repeat controls.

Guest settings belong to the local profile. The signed-in app saves tuning and weekly order in the private library JSON under `discovery`. The [API guide](../backend/README.md) describes the accepted fields. No external recommendation service or Spotify account is needed.

## Guest preview and checks

The separate Floot preview and `floot/radio.html` use browser storage, a smaller ranking model and the same eight clips. Try the mix, tune it, start radio from the song menu and hide or restore a track. The Flutter build contains full library integration, account sync and the native player. The comparison gallery shows actual Flutter renders for the nine views in [section 19](screens.md).

- Run `flutter analyze`, `flutter test` and `bash test/review.sh` from the project root. The review covers 196 screen states at five size and text combinations, including 175% and 200% text.
- In `backend`, run `npm run check` and `npm test`. These cover invalid feedback and weekly dates, account isolation, backward compatibility, stale revisions and queue storage.
- Run the development server against a disposable database after building Flutter web. With Playwright available to Node, run `node test/browser/discovery.cjs` from the root. The test creates a temporary account in the development database, plays and pauses a track and checks the weekly order and feedback across two browser profiles. Use `PORT` for a custom local port and `CHROMIUM_PATH` for a local Chromium executable.
- The iOS build, background playback and VoiceOver still need physical iPhone verification.

