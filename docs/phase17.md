# Phase 17 · Notifications and messaging

## User stories

- I can see unread messages on Home, read a conversation as replies arrive and check whether my last message was seen.
- I can send a song or a playlist snapshot. The recipient can open the song or save a separate copy without gaining access to my library.
- I can invite someone into my active listening session from Messages. Invitations are addressed to one account, require a deliberate join and stop working when I stop hosting.
- I can filter activity, mark one alert or all alerts read and choose which types of activity I receive.
- I can opt into generic iPhone alerts on a signed-in device and stop delivery by disabling them or signing out.

## Try it in Flutter

1. Follow the root README to run the web app and API. Sign in to two different accounts in separate browser profiles. In **Home → Messages**, create community profiles. Follow each other and approve both requests. Alternatively, both accounts can allow direct messages from everyone.
2. Open a conversation from the listener profile. Send a text or choose **Share music** with the plus button. Choose a song or playlist, add an optional caption and tap **Send**. The pending card can be removed without losing the text. Open the other account’s conversation to see the read receipt.
3. Open a song to see the release. Open the playlist and choose **Save a copy** to add its available tracks to the recipient’s library in order. A snapshot does not include a private playlist identifier, grant editing rights or track later changes.
4. Host a session from **Settings → Listening devices → Listen together**. From **Listeners**, choose **Invite via Messages** and select a recent conversation. If an active host is in chat, the attachment sheet can also offer **Listening session**. The guest opens the card and chooses **Join invited session**. Membership is checked again by the server. An invitation is available to the addressed account for up to 24 hours while the sender is the active host. The host’s room code is never included. A guest already in a room needs to leave that room before joining another.
5. Tap the bell in **Messages** for activity. Select **Unread**, **Messages** or **Invites**. Opening an alert marks it read. **Mark all read** covers alerts through the newest one displayed. Reading the activity feed is independent of opening a conversation.
6. In **Notification settings**, change alerts for messages, invitations, followers and discussion. Disabling a category silences new alerts, while conversations and existing activity remain available. The Home message badge combines unread messages and non-message alerts without counting a message twice.

## Delivery and privacy

Active conversations and inboxes wait for a server change signal. The signal contains no message content. The app fetches updates with the current account credentials and falls back to periodic refreshes if the live connection fails. A single development server sends immediate signals for direct messages and read receipts. The seven-second timeout also picks up changes made elsewhere. Home badge totals refresh every five seconds while Home is visible.

Automatic push delivery is off without Apple credentials. See the backend README for the five APNs settings. The device switch appears on the notification settings page and requires a supported iPhone and a configured server to enable. iOS asks for permission after the user opts in. A tap on the generic alert opens activity. Sign-out removes the associated registration when the server session is deleted.

## Preview and verification

The Floot page and bundled `floot/messages.html` are a browser-only guest preview. Open the preview in two tabs on the same origin. Choose **Switch listener** in one tab and select Uma Rivera. Send a song from Alex, play it in Uma’s tab and send a playlist back. Use the plus button to try the sample invitation. Guest data uses browser storage, is limited to the most recent 200 messages and is separate from Flutter accounts. Use sample text in this preview.

The Flutter review includes states 18.01–18.08 with sample accounts. Run `flutter analyze`, `flutter test` and `bash test/review.sh`. Run `npm run check` and `npm test` in the backend directory. With Playwright and Chromium available, `node test/browser/messaging.cjs` runs the two-account check on a disposable loopback server. Set `PORT` and `CHROMIUM_PATH` to override defaults. For the standalone guest check, serve the project root on loopback port 8957 and run `node test/browser/messaging_preview.cjs`.

Physical sign-in, Apple permission prompts, signing, APNs delivery, cold-start taps and background behavior still require an Xcode build and an iPhone. The backend tests inject a fake delivery service and use no real Apple device credentials.
