# Phase 20 · Advanced artist experience

## Listener stories

- I can open an artist from Home, Search or Library and see whether the catalog editor has verified the profile.
- I can browse albums and singles, play popular tracks in sequence and save an artist’s playlist to my library.
- I can follow an artist, choose in-app release alerts and keep the read state when I change devices.
- I can open concert details, save dates and keep a wishlist of merchandise and sizes.
- I can see my recent plays, decide whether my listening contributes to public counts and see aggregated activity when enough listeners participate.

## Walkthrough

1. Search for **Nova Lane** and open the artist result. The direct web route is `/#/home/artist/nova-lane`. Check the verified badge, use the play button and open **About**. Compare with Saint Static, whose profile has no badge.
2. Tap **Releases**. Switch between albums and singles and open **Past Midnight**. Start **Neon Rain**, then check that **Slow Motion** comes next in the album queue.
3. In **Playlists**, play **Soft lights** or use the playlist icon to copy its five tracks to your library. You can change the copy independently of the artist’s selection.
4. Use **Events** to view the existing tour schedule and save a date. In **Merch**, choose a tee size and save it to the wishlist. Open another artist’s store to see the same wishlist. Change the size, add a vinyl record or remove either item.
5. Open the bell beside the artist’s play button. **In-app alerts** also follows the artist. The inbox initially shows available releases from subscribed artists. Unopened albums and singles count once each. Open one or mark all read. You can return through the bell on Home or Following. Unfollowing disables the subscription.
6. Open **Stats** to check four weeks of personal plays. Signed-in listeners can opt in to audience counts for all artists. Leave this off to keep your plays out of public counts. After a change, let the library save and tap Refresh stats.
7. Sign in on a second device after saving. Check that your release subscriptions, read state, saved playlist, concert bookmarks, wishlist sizes and audience preference appear in that account.

## How the data works

The eight fictional artists have a single, a two-track album and a curated playlist each. All 24 music tracks are short original samples. The 16 new instrumental samples can be regenerated with Python and FFmpeg using `python3 tool/artist_sessions.py`. This also rebuilds the seed SQL and Dart album metadata. Run `dart format lib/features/catalog/album_data.dart` afterward. The six verified badges are catalog metadata. Artist identity verification and applications are outside this demo.

The TypeScript service adds profile flags and release dates through migration 012. The guest can use the bundled catalog when startup cannot reach the service. An online catalog response controls which releases appear, including withdrawals. The release inbox refreshes with the catalog on app start. It uses in-app badges only. Merchandise is an illustrative collection with local prices in USD and a synced wishlist. No checkout, fulfillment or ticket purchase runs.

The Flutter app keeps its most recent 200 play events. The personal chart includes today and 27 prior local calendar days. Audience totals count distinct account, track and timestamp combinations in the past 28 days from signed-in accounts that currently opt in. Only published tracks contribute. The artist summary requires three distinct listeners and each track has the same threshold. Sparse groups show no public count. Rankings fall back to personal history, then catalog order. Aggregate counts are estimates from client history. They are unsuitable for royalty accounting.

## Verification

Run the commands from the project root after the setup in README.md.

```sh
flutter analyze
flutter test
bash test/review.sh
cd backend
npm run check
npm test
```

For a two-session integration check, build Flutter web, start the development API on a disposable database and run `node test/browser/artist.cjs` in a second shell from the project root. Playwright must be installed. Set `CHROMIUM_PATH` and `PORT` if needed. This check creates a temporary listener on the loopback development server.

The separate Floot guest demo uses the same artwork, track IDs and recordings. Its browser storage is separate from Flutter and account sync. From the extracted project, serve the folder with `python3 -m http.server 8957 --bind 127.0.0.1` and open http://127.0.0.1:8957/floot/artist.html. See section 21 in [the screen index](screens.md) for the 13 Flutter review states. The gallery uses fixtures for listening history and saved items.

Flutter web and the TypeScript service can be exercised on Linux. Building and signing the iOS target, physical-device audio, safe areas, VoiceOver and background behavior still need verification on macOS and an iPhone.
