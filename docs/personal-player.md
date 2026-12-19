# Personal player

## Listening on your own device

Open a track and tap the mini player or swipe up. Swipe across the cover to skip. Pull down on the cover or the title bar to minimize. A short pull snaps back. Tap **Queue** in Now Playing to see the upcoming songs without leaving the player.

- Tap or drag the handle to change the height. Drag it down from the smaller size, tap outside, or use Back to dismiss it. The player remembers the last settled height. Opening a queue directly from another screen uses a full page.
- Drag a track by the lines on the right to move it among the upcoming songs. The current track and earlier songs retain their positions. Manual reordering sets the new order and ends shuffle. **Edit queue** still supports arrow controls and a draft you can cancel.
- Shuffle, repeat and the sleep timer stay within reach at the bottom. Tap the speed in Now Playing to select 0.75× through 2×. Music and spoken audio have independent speeds.
- **Settings → Reduce motion** and the iOS accessibility preference both suppress the new player transitions. **Settings → Player haptics** controls touch feedback on iOS.
- On iPhone, open **Listening devices** and tap the AirPlay icon for the system output picker. The current output comes from the local audio session. Output names and identifiers stay on the device. Lock screen metadata uses artwork packaged with the app.

## Storage and connection

Guest choices use local preferences. Signed-in listeners use the existing authenticated `GET` and `POST /_api/account/library` and PostgreSQL listener state. The optional `playerPrefs` object contains `speed`, `haptics` and `expandedQueue`. A missing value defaults to normal speed, haptics enabled and the smaller queue. The API rejects unsupported settings. Updates check the listener and the saved revision. Older clients that omit the field leave it intact. Reopen or refresh the account to load changes from another device.

The development API binds to the local computer. An iOS simulator on the same Mac can reach the default loopback address. For a physical phone, use a reachable, trusted HTTPS endpoint configured with `flutter run --dart-define=SIDEWAVE_API=https://your-server.example`. No server is required to use the bundled guest tracks. The development server has no public deployment.

## Design references

The Spotify iOS [listening](https://mobbin.com/flows/110c08ea-444c-48c8-9c0a-9ef6aa2389f5?tab=screens&utm_source=chatgpt&utm_medium=ai-assistant&utm_source_platform=mcp), [queue presentation](https://mobbin.com/flows/a962f177-fc3c-4a7a-a503-94e633d446a7?tab=screens&utm_source=chatgpt&utm_medium=ai-assistant&utm_source_platform=mcp) and [queue reordering](https://mobbin.com/flows/eb0944b9-888a-48b2-bed6-917cc124394b?tab=screens&utm_source=chatgpt&utm_medium=ai-assistant&utm_source_platform=mcp) flows on Mobbin show the player, a dimmed background, compact and expanded queue heights, lifted rows and pinned controls. These were still frames. The easing, timing and gesture thresholds are Sidewave choices.

## Checks

Run from the project root.

```sh
flutter analyze
flutter test
flutter test test/personal_player_test.dart
(cd backend && npm run check && npm test)
```

For browser integration, build Flutter web and start the API on a disposable local database. With Playwright and Chromium available, run `node test/browser/personal_player.cjs` for two sessions of one test account. Run `node test/browser/playback.cjs` for playback and queue controls. Both accept `PORT` and `CHROMIUM_PATH`. The account test generates a unique local account and does not send email.

On macOS, run the RunnerTests target in Xcode. On a physical iPhone check the AirPlay picker, switching outputs during playback, lock screen artwork and controls, system Reduce Motion, haptics on and off, and VoiceOver with the queue handle. These checks require Apple hardware and the native build.
