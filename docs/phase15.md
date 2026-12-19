# Phase 15 · Audio player and listening experience

## Listener stories

- I can read timed lines in Now Playing, jump to a line and see the highlight track playback, including after a seek.
- I can choose continuous playback or a short crossfade, hear the difference and adjust bass, mids and treble.
- I can stop after the current track, set a custom timer or extend a countdown.
- I can review recent listening, compare my top artists and tracks and see activity for the past week.
- I can control playback from the iPhone lock screen. My player respects Reduce Motion, pauses on interruptions and keeps the active track and queue in sync.

## Scope

The eight Sidewave samples are instrumental. Their original timed demo lines demonstrate lyric interaction. They are not transcriptions. Effects are designed for the bundled preview catalog. The standard player continues to use just_audio. The development API stores listening events and sound preferences with the existing account revision. The sleep timer is local to the active session.

## Try the player

1. Start **Violet Skies** from an ordered playlist containing at least two tracks. Open Now Playing. Use **Lyrics** to follow the four timed lines. Tap a line to seek. Each line covers one quarter of the decoded duration. Skipping to the next preview replaces the text.
2. Open **Sound**. **Standard** plays individual tracks. **Gapless** joins neighboring samples directly. **Crossfade** overlaps them by 0.25 to 2 seconds. The overlap cannot exceed half the shorter track.
3. Choose **Bass boost**, **Acoustic** or **Vocal**. Adjust bass, mids and treble individually. **Reset** restores standard playback and flat EQ.
4. Open the moon icon. Select a preset, set 1–120 minutes or choose **End of track**. Extend a running countdown by five minutes or cancel it. The end-of-track setting stops automatic advancement, including repeat.
5. Open **Listening stats** from the player or Recently played. Compare the last seven calendar days with up to 200 recent starts. Playing the same release again counts as another start. Resuming from a paused position does not add a second play. A listener with an older account starts with an empty chart because the original history stored only one record per release.

## How playback works

The standard flat player uses just_audio. The optional mixer decodes the remaining Sidewave samples in the current queue. It joins their PCM frames or combines overlapping frames using a linear gain ramp. It applies a three-band equalizer at 180 Hz, 1 kHz and 5 kHz with headroom for boosts. The title, timed lines, queue position and system media metadata change at the start of the incoming track.

Flutter web and the Floot guest demo use the same Web Audio engine. Flutter on iOS uses AVAudioEngine, AVAudioUnitEQ and AVAudioUnitTimePitch. iOS reads the eight mono 22.05 kHz MP3s from the application bundle. The preview mixer is designed for these short music samples. The end of a queue, repeat wraps, manual skips and edits that rebuild a mix can have a short pause. The web mixer changes pitch with playback rate. Other music streams and podcasts keep their existing playback paths.

Signed-in listeners sync sound preferences and the bounded play log through the development API. The separate Floot guest preview stores data in the browser. For the standalone guest player use HTTP on loopback as described in README.md. On mobile the four listening tools appear under the transport bar. Use the queue icon for Library, Search, For you and Queue.

## Verification

- Run `flutter analyze`, `flutter test` and `bash test/review.sh` from the project root. Section 16 covers seven player views at five size and text settings. Run `npm run check` and `npm test` from the backend directory.
- With Chromium and Playwright available, start the built Flutter web app and backend, then run `node test/browser/listening.cjs` and `node test/browser/playback.cjs`. The first test inspects the rendered audio buffer and filter gains, seeks to a cue and verifies the next track and history.
- Serve the project root on loopback at port 8957, then run `node test/browser/player_tools.cjs`. The default four-track mix measured 22.56 seconds without overlaps and 19.56 seconds with three one-second overlaps. Browser tests also cover timer extension and cancellation, stopping at a track boundary, listening statistics, persistence and reset.
- PORT and DEMO_PORT override the two server ports. CHROMIUM_PATH selects a local Chromium executable.

## Physical iPhone checks still required

The Flutter tests exercise audio_service command handling and a mocked iOS mixer channel. The Linux environment cannot build or run the Swift audio engine. Run the macOS iOS workflow and verify the following on a physical device before release.

1. Play a playlist in each transition mode, lock the phone and leave the app in the background through multiple track changes.
2. Check title, artist, queue position, playback speed and seek behavior from the lock screen and Control Center. Try play, pause and skip from headset buttons.
3. Disconnect headphones, interrupt playback with a call, restore the audio route and test a sleep timer while locked.
4. Check the new screens with VoiceOver, large text and Reduce Motion. Confirm that rapid sound changes, signing out and dismissing the player leave no audio running.

