# Phase 16 · Social and collaborative listening

## Listener stories

- As a host, I can start a party with one song or up to 40 tracks from my library and share a short code. I can see votes and choose what plays next.
- As a guest, I can join on another device, hear the same part of the song, mute just my device and rejoin the timeline. I can add music, vote for a particular queue entry and react without interrupting the host.
- As a listener, I can accept or decline the host’s invitation to a shared copy of the queue. I can keep the playlist after the session ends with the access I was offered.
- As a friend, I can see recent songs from mutual followers who opt in. I control when my own listening becomes visible and can stop sharing at any time.

## Try the Flutter app

Use the local web build and server in the README. Sign into two different accounts in separate browser profiles. The guest interface is a walkthrough. The account version uses a shared database.

1. In **Recently played**, tap the people icon and choose **Open session**. You can also use **Settings → Listening devices → Listen together**. On the first account, choose **Start session** or **Start from playlist**. Add at least three songs to try reordering.
2. Copy the session code. On the other account, choose **Join with code**. The host controls play, pause, seeking and track changes. **Mute this device** affects one device. **Resync sound** reloads the local source. If you see **Enable sound**, tap it first.
3. Send a reaction in **Playing**. In **Queue**, choose **Add music** or vote for an upcoming track. Tap the thumb again to withdraw a vote. The host opens the three-dot menu on a later track to choose **Play next**. The host can also play it immediately or remove it.
4. Open **Listeners** as the host, choose **Save and invite**, name the playlist and select viewing or editing access. The host gets a shared playlist with one copy of each song in first occurrence order. Current connected guests can accept or decline. Guests joining later receive no invitation. Leaving or ending the session expires unanswered invitations. An accepted copy remains available from **Library → Shared playlists**. The playlist owner can revoke access.
5. Open **Friend activity** from Recently played. Set up community profiles, follow each other and approve any private follow requests. Turn on **Share listening activity** on one account and start a sample in the regular player. After account sync the other account can see the song and open its release. Turn off sharing and refresh the other account to confirm removal.

## Privacy and timing

Activity sharing defaults to off. The feed shows the latest eligible public catalog play per mutual friend over the last 24 hours, up to 50 people. Turning sharing on starts a new window. Plays before that time are excluded. Either direction of blocking and either missing approval hide the entry. The feed refreshes every ten seconds while open. The server uses the timestamp from the synced play log. Listening sessions do not publish activity on your behalf.

The active room refreshes every half second. Votes follow individual queue entries, including duplicates. Guests see totals and their own votes. The most recent reaction per person displays for 6.5 seconds. Room state is authoritative on the server. The app estimates one-way delay and corrects drift above 280 ms. This gives approximate synchronization and can vary with network delays and audio hardware. Backgrounding pauses local room audio. Hardware playback, interruptions and device handoff still need checks on physical iPhones.

## Preview and verification

The Floot **Listen together** page and the bundled `floot/party.html` are a separate guest demo. They share sample state across tabs on the same origin and browser profile. Open a second tab and choose **Try another role → Join as Uma**. The sample friend list is illustrative. Invitations demonstrate the latest shared queue locally. Use the Flutter app with the development API for independent accounts, persistent playlists and privacy controls.

Run `flutter analyze`, `flutter test` and `bash test/review.sh` from the project root. The eight new states are 17.01–17.08 in the screen index. Captures use fixture data and the actual Flutter widgets. In `backend`, run `npm run check` and `npm test`.

With Playwright and Chromium installed, run `node test/browser/party.cjs` from the project root against a disposable development server. The script signs up two random local accounts, creates a room from a playlist, checks a guest vote and a host promotion, compares both audio playheads over two tracks and verifies playlist access. Set `PORT` to change the loopback port and `CHROMIUM_PATH` to select a Chromium executable. To test the separate guest demo, serve the project on loopback port 8957 and run `node test/browser/party_preview.cjs`.
