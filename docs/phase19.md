# Phase 19 · Podcasts and audiobooks

## Listener stories

- I can browse the existing shows, follow them, see new episodes from subscriptions and play a sample from episode details.
- I can pick up a story from my last position, move to another chapter, change speed or fall asleep at the end of a chapter.
- I can save specific moments, return to them on another device and remove bookmarks I no longer need.
- I can keep an episode or chapter on this device, play it without a connection and remove the copy without losing my place.


## Walkthrough

1. Open **Home → Podcasts → Podcasts & audiobooks**. In Library the same shortcut appears after saved releases on compact screens. The direct Flutter route is `/#/home/spoken`.
2. In **Explore**, use the plus next to a podcast to follow it. Tap **Following** to see its episodes by release date. Tap an episode to open the player. You can also reach the player via **Listen** on any episode detail page.
3. Select **The Last Ferry** or **A Field Guide to Quiet**. Tap the plus to save the book, select a chapter, then play. Each book advances through its chapters automatically. The player has a transcript, a position slider, 15-second skip controls and playback rates from 0.75× to 2×. The moon button stops playback after a duration or at the end of the current recording.
4. Tap the bookmark icon while listening. **Saved** lists saved books, episodes and moments. Open **Bookmarks** in the header to jump to a timestamp or remove it. A bookmark stores a whole second. You can keep up to 100 moments.
5. Navigate back to use the mini player. Pausing keeps the last position. **Continue listening** shows unfinished episodes and books. Completed recordings can be replayed. Music and spoken audio take turns using the player controls.
6. Tap a download icon to keep an episode or chapter on this device. Open **Downloads** inside Listen. Remove a copy with the checkmark and confirm. Your bookmarks and listening position remain.
7. For cross-device playback, sign in and pause after listening for a few seconds. Once the library saves, sign into the same account in another browser profile, then open the chapter. Check its position, playback speed and bookmarks. A second device needs its own downloads.

## Data and sample limits

The Flutter app stores recent positions, completion, bookmarks, speed and saved books in `sidewave.spoken.v1`. Guest progress uses local preferences. Signed-in listeners sync through the existing library revision and conflict controls. Progress checkpoints occur during playback, at pauses, on seeks, on chapter transitions and when dismissing the player. A sudden exit may lose the most recent seconds. The timer belongs to the current session.

The project contains 17 narrated previews of the existing episode summaries and two original three-chapter stories. All 23 tracks use Flite synthetic narration. The titles, authors and hosts are fictional. Audio and transcripts are included. To regenerate the Flutter samples from the repository root, use Python 3 with FFmpeg built with Flite, libmp3lame and ffprobe installed. Run `python3 tool/narrate.py` followed by `dart format lib/features/spoken/narration.dart`. Rebuild Flutter after regeneration.

These are public sample files. iOS bundles them with the app. A download stores a verified copy under application support on iOS or Cache Storage on web, scoped to the local profile. The app checks SHA-256 before using the copy. Browser storage can be evicted. For web offline playback, load the app first and download the item before disconnecting. Starting the whole site without a connection is outside this test. Closing an account attempts to erase its device copies.

## Guest preview and verification

The companion page in Floot or `floot/spoken.html` runs separately with browser-local choices. It includes all 23 samples, transcripts, following, saved titles, bookmarks, speed and timer controls. Use Flutter for device downloads, private library sync, native controls and the exact layouts in section 20 of [the screen index](screens.md).

- Run `flutter analyze`, `flutter test` and `bash test/review.sh` from the root. The review renders 207 states at five combinations of width and text scale, including 175% and 200% text.
- From `backend` run `npm run check` and `npm test`. See [the API guide](../backend/README.md) for document limits.
- Build Flutter web and start the development server against a disposable database as described in the main README. With Playwright available to Node, run `node test/browser/spoken.cjs` from the root. Set `CHROMIUM_PATH` if needed. The test creates a local listener, downloads a chapter, blocks further MP3 loads, tests playback and offline replay, restores progress from a second profile, advances chapters and verifies the end timer.
- Physical iPhone checks still include background playback, headset events, system media controls, VoiceOver, on-device file removal and interruption handling.

