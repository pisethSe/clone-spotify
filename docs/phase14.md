# Phase 14 · Advanced library and playlist management

## Listener stories

- I want to organize playlists by occasion, pin favorites and find them by name, folder, artist or track. Removing a folder should keep all its playlists.
- I want a playlist that follows my saved tracks, recent plays or followed artists. I can preview matches and change the rule without rebuilding the list.
- I want to choose a cover from the catalog or restore the automatic cover.
- I want to copy, move or remove several tracks at once. A full destination must never cost me tracks.
- I want my personal organization to follow my account across devices. If two devices edit the same version, I want a chance to resolve the conflict.

## Workflow

Open Library and tap the folder beside Playlists. Use the sort button to change the order within pinned and unpinned groups. Use the plus button to create a folder, choose Smart playlist for a live collection, or use New playlist in Library for a manual collection. Open the menu beside any playlist to organize it. Tap the checklist inside a playlist to select tracks.

Smart playlists hold one rule and display up to 100 available matches. They can be copied into manual playlists. The playback queue and shared copies capture the tracks at the time of the action. Folder membership, pins, cover choices and rules stay private.

Signed-in changes use the existing account save and refresh flow. Refresh on the second device to load a newer version. Guest changes stay on the device.

## Account behavior and limits

Open the account screen and select **Refresh from account** when local changes have finished saving. Sign-in and refresh load the latest snapshot. A stale save leaves the local edits on the device. **Use account copy** asks before discarding them. There is no background push or automatic merge.

The library supports up to 50 folders, 100 playlists and 100 tracks per playlist, subject to the existing 96,000-character account payload limit. A playlist belongs to one folder at a time. Pins stay above other playlists. The sort order applies to both groups. Covers use catalog artwork. If a selected image becomes unavailable, the playlist falls back to its automatic cover.

Copying or moving a selection appends new tracks in source order and skips duplicates. A full target rejects the entire change. Tracks missing from the current catalog remain in stored manual playlists. The smart rules show saved tracks newest first, listening history in playback order with the latest first, or tracks from followed artists in catalog order.

## Guest preview

The Floot guest demo opens in Library with two sample folders, two manual playlists and one smart playlist. Select **Organize Night drive** using the three-dot menu. Try a different cover and move tracks to Slow mornings. Play a sample and create a Recently played smart playlist. Use the headphones button on smaller screens to open the player. Saved changes remain in this browser.

The guest demo uses eight sample tracks and independent browser storage. Account sync uses the Flutter app with the development API. The demo and the app are separate implementations. The Flutter build includes the full account, shared playlist and podcast flows.

## Verification

Run the Flutter and backend setup from README.md. From the Flutter directory run `flutter analyze`, `flutter test` and `bash test/review.sh`. The review checks 164 states under five display settings. Section 15 covers the organizer, sorting, smart rules, organization menu, folder chooser, cover picker, bulk selection, copy destination and smart playlist details. Run `npm run check` and `npm test` in the backend directory.

With Playwright and Chromium installed, use the following checks from the app root.

- Run `node test/browser/library_sync.cjs` against a disposable loopback development server. The check creates one random test account, opens two browser profiles and verifies edits in both directions. The account stays in that development database.
- Serve the extracted project from the root directory with `python3 -m http.server 8957 --bind 127.0.0.1` and run `node test/browser/library.cjs` in a separate terminal. This checks the companion demo at phone and desktop widths. Run `node test/browser/search.cjs` with both servers running to check search and playback.
- PORT selects the Flutter development server. DEMO_PORT selects the guest companion server. Set CHROMIUM_PATH to use a system browser.

Physical iPhone, VoiceOver and production deployment checks remain open. The screen review uses Sidewave sample data. The original January reference archive was unavailable for direct comparison.
