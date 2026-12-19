# Phase 12 · Personalized music discovery

## Listener stories

- I can start with no history, choose a few artists and see relevant music on Home.
- I can replay a recent song in one tap and open the full history when I need an older one.
- I can play a daily selection that mixes familiar tracks with discoveries, see why each was selected and save it as a playlist.
- When a suggestion misses, I can hide it, undo the change or bring it back later. My saved music and current playback stay intact.
- I can sign in on a second device and find the same daily selection and hidden tracks after my changes sync.

## Try it in Flutter

1. Finish setup or skip it. Play a sample on Home. The **Recently played** section now has a shortcut to that track. It holds up to four distinct tracks, newest first. Tap **See all** for the history grouped by date.
2. Open **Daily Mix** on the All or Music tab. The track list explains each suggestion. Use the green play button or start from a row. The mini player, queue, repeat and shuffle work as they do for playlists.
3. Tap **Save as playlist** for a separate editable copy. It stays in Library when tomorrow’s selection changes.
4. In a suggested track’s menu, select **Hide recommendation**. Try **Undo**, or use the sliders icon next to **Hidden recommendations**. Restore a single track or the entire list. Search, your library, replay shortcuts and any music already queued stay available.
5. To check account sync, use a development account, allow its edits to sync, then sign in from a second browser profile. Guest preferences belong to the original device.

## How the selection works

The Flutter client ranks available tracks using followed artists, saved releases, recent listening order and genre matches. Where possible, the list under Start listening skips the tracks already visible as replay shortcuts. A new listener can start with the catalog alone. Each day uses the local calendar date to rotate candidates. Daily Mix alternates familiar tracks with discoveries when both exist and contains up to six distinct samples.

Opening the card or pressing play saves the day's track IDs. Playing the mix updates Home while the mix keeps its order. If you hide a track or a release disappears, another eligible track can fill the gap. The new selection has its own queue identity. A running queue keeps its current contents until you change it. The app offers a fresh selection after local midnight. Sparse catalogs can yield repeats.

The development API stores the dated selection and hidden IDs in the existing private, revisioned listener document. Older clients can omit the fields without dropping them. A guest stores both on the device. Ranking runs locally with the same bundled or server catalog used for playback. No new service or database migration is required.

## Verification

- Flutter tests cover a new listener, small catalogs, daily rotation, ranking, duplicate history, withdrawn tracks, saved mix order, guest controls, account separation, restoration, playback and playlist navigation.
- API tests check a second session, privacy, conflicts, older clients, invalid dates, duplicate tracks, invalid IDs and size limits.
- The Flutter browser check plays actual sample files, advances to the next track, verifies the stored queue and recents, reloads without autoplay and replays a recent track.
- The screen review covers 148 states in five configurations, including 175% and 200% text. Frames 13.01 through 13.04 cover the new Home, Daily Mix, hidden tracks and empty recommendations.
- The Floot preview is a separate React demo using browser storage and the same eight short recordings. It supports playback, saves, recent tracks and hide/restore. Account sync, onboarding preferences and saving a playlist are in the Flutter project. The comparison images come from Flutter.

Run `flutter analyze`, `flutter test` and `bash test/review.sh` in the project. Run `npm run check` and `npm test` in the backend directory after installing dependencies. With Playwright and Chromium available, run `node test/browser/playback.cjs` against the built Flutter app and local API. To check the companion demo, serve the extracted project on local port 8957 with `python3 -m http.server 8957 --bind 127.0.0.1` and run `node test/browser/discovery.cjs` in another terminal. Set CHROMIUM_PATH if using a system browser.

The catalog has eight fictional artists and eight short recordings. Recommendations use explicit rules. Physical iPhone playback, VoiceOver, production catalog coverage and production deployment remain unverified.
