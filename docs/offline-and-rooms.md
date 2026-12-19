# Phase 7 · Offline and shared listening

## Listener stories

**Save music for a trip.** I can register my phone, choose individual public previews and see the storage used, expiration date and download progress. I can play a complete saved file without a network, renew a download or remove it. My downloads stay separate from another account. An interrupted download never appears as playable.

**Manage my devices.** I can see my registered devices, rename one and remove it remotely. On the next successful check that device loses its downloads. While disconnected, the app honors the last valid seven-day grant. An expired grant requires a new online check. The eight public samples are eligible. Private clips and the subscription stream are excluded.

**Choose alerts.** I can opt in to download notifications per device. The app asks the operating system only after I select the setting, explains a denial and lets me turn alerts off without changing community notifications.

**Start a listening room.** I can share an invitation code and see the listeners who join. I control play, pause, seek and track selection. Members can add published samples. The group hears the same queue on a shared timeline. I can transfer hosting or end the session. Only a host can change playback for everyone.

**Join and reconnect.** I can enter a code, see the current track and queue, enable sound on my own device and leave without ending the room. A short network interruption shows a reconnecting state and restores the shared position. A remaining listener can take over automatically if the host disconnects. Blocked listeners cannot join the same room.

## Acceptance checks

Verify device ownership, notification opt-in and refusal, offline playback from saved bytes, expiry, removal and sign-out. Use independent signed-in clients to test room membership, queue edits, host-only commands, clock alignment, handoff, interruption recovery, leaving and ending. Check the smallest phone layout. Verify permissions, audio interruptions and cold-start offline playback on an iPhone before release.

## Run the walkthrough

1. Install the tools listed in the README. Build Flutter web, start the Node development API and sign into Sidewave. Use a second browser profile with a different account for the listener. Billing can remain disabled.
2. Open **Library → Downloads** and download two tracks. The first download registers the device. Under **Saved music**, disconnect the network and play a track. Check that playback advances without a request to the catalog or media server. Reconnect and open the track menu to renew or remove it.
3. Open **Settings → Listening devices**. Rename the device and enable download alerts. Refuse permission on one device and confirm that the preference remains off. On another device, grant permission and save a new track. Verify notification presentation on a physical iPhone. Remove a device using a different signed-in installation on the same account. Reopen Downloads or refresh on the removed device.
4. Open **Settings → Listening devices → Listen together → Start session**. Copy the code. On the second account use **Join with code**. Add a track from the listener, play and seek as host, mute just one device, and switch to another track. Listeners can see each other’s display names. Avoid sharing the invitation publicly.
5. Disconnect one device for several seconds and reconnect. Leave the host disconnected for over 18 seconds and keep the second account in the room. Confirm it becomes host. Reconnect the original host within 90 seconds and transfer hosting back. Test **Leave session** and **End session** separately.

## Design choices and limits

- Downloads use the eight public MP3 previews. The API returns the file size, SHA-256 digest, path and a renewable seven-day grant. The app checks the bytes before saving and before playback. Native files reside in application support and web files in Cache Storage. A local manifest distinguishes API origins, accounts and installations. Sign-out removes the offline launch shortcut. It leaves the account's saved files available after signing back in.
- The app refuses expired downloads based on device time. Removal and unpublishing take effect at the next successful rights check, including when the downloads view opens or resumes. These public previews have no DRM. The user can still listen to public samples elsewhere in the app. Private media and paid downloads would require separate distribution rights and a protected license design.
- A native launch during a network outage can open the last listener's saved previews without restoring an authenticated session. A server rejection clears this option. Web playback requires the app to be loaded before going offline. Browser storage may be reclaimed. No service worker is installed.
- Up to eight installations can register per account. Download completion alerts are opt-in, local iOS or browser notifications. This release includes no remote push delivery. Existing community alerts remain independent.
- Each room has a random ten-character code, at most eight accounts and a queue of up to 40 entries. One account can participate in one room at a time. The app polls every 500 milliseconds while the room is open. The server advances playback from a timestamp and track durations. The client compensates for estimated network travel time and seeks after drift above 280 milliseconds. Synchronization is approximate. Backgrounding pauses local sound. The next foreground snapshot resynchronizes it. On a restored session, tap **Enable sound**.
- After 18 seconds without a host heartbeat, a connected listener takes over. The server prunes inactive members and rooms after 90 seconds on the next room request. Leaving explicitly removes membership immediately. A block removes the other listener from the shared room. A host transfer changes command permissions immediately. A short disconnect does not automatically repeat an edit.
- Floot is a separate browser walkthrough. It saves small audio previews in browser storage, displays optional in-app download confirmations and demonstrates the room with a sample listener. Use the Flutter build and API for live cross-account sessions.
- Before launch, test physical iOS playback, notification authorization, audio focus, airplane mode and lock/unlock behavior. Verify the room clock under poor network conditions and add production monitoring, load tests and cleanup jobs.
