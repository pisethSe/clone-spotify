# Phase 10 · Playback and queue

## Listener stories

- When I start a playlist, I hear its tracks in order. I can pick a middle track without adding the whole catalog to the end.
- I can shuffle without changing the current song, turn shuffle off and get the original order back.
- I can play one track again, repeat the collection, or stop at its end. Manual skips remain available in repeat-one mode.
- I can decide what comes next from Home, a release or a playlist. I can undo a removal, and my settings survive a restart without autoplay.

## Try it

Start a playlist with two or more samples, then open the mini player. Swipe the cover or use the arrow buttons to switch tracks. The shuffle icon and repeat icon show a green dot when active. Repeat cycles from off to all, then one, then off. The player also has speed, device, sleep timer, sharing and saved-library controls.

Open a sample’s menu to use **Play next** or **Add to queue**. Each track can appear once. A second addition moves that track. The current track and the final entry are protected from removal. The queue menu includes **Remove from queue** and a short **Undo** action. Editing a queue leaves the source playlist unchanged. **All samples** restores the catalog.

Guest data stays on the device. The development API stores queue order, source, title, repeat mode and the original order for a shuffled queue in the existing versioned listener document. The server validates unique track IDs and requires the original order to match the current set. A legacy client can omit the new settings. If it replaces the track sequence, the server drops obsolete shuffle metadata. No database migration is necessary.

The app queues a snapshot of the playable tracks in a mix or playlist. Shared-playlist updates do not rewrite an active queue in the background. Active playback and the queue use the same skip rules for the app and the iOS media session. Platform support determines which headset and lock-screen buttons appear.

## Verification

Unit tests cover completion, single-item loops, explicit skips, queue edits, restoration, missing tracks and system media commands. Widget tests cover the playlist controls, swiping artwork, queue menus, removing and undoing. API tests exercise account isolation, version conflicts, persistence, older clients and invalid payloads.

The browser test plays real samples in a fresh Chromium guest session. It checks that **Violet Skies** repeats, advances to **Glass Hours**, wraps to the start, reloads paused and stops at the playlist boundary when repeat is disabled. It checks the audio element's source as well as the Flutter display. This caught a web player issue where the previous audio URL could survive a track change.

Run the development server as described in the README. Then run the following from a second terminal in the extracted project. The test uses port 8080 by default. Set PORT if you started the development server on a different port. To use an installed Chromium executable, set CHROMIUM_PATH.

```sh
npm install --no-save --package-lock=false playwright
npx playwright install chromium
node test/browser/playback.cjs
```

## Preview scope

Open `floot/player.html` from the extracted project to try a lightweight browser player that uses the same artwork and eight original sample MP3s. Keep the adjacent assets directory intact. It can also run over a local HTTP server. Its queue, sample playlists and saved indicators are stored in the browser separately from the Flutter account. This preview uses React. Run the Flutter project to inspect authentication, downloads, the full library and system media controls. Actual iOS playback, interruptions and lock-screen behavior still need physical-device validation.
