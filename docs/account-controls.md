# Phase 8 · Account controls and launch readiness

## Listener stories

**Recover access.** From Sign in, I can request a single-use email code, set a new password and sign in again. Requests give the same answer for registered and unknown addresses. Codes expire after 15 minutes. A successful reset closes existing sessions.

**Take my data with me.** As a signed-in listener, I can confirm my password and save a readable JSON file containing my server data. I can save each of my available creator recordings separately. The export tells me what is included and omits login credentials, recovery codes, private messages written by others and internal moderation evidence.

**Delete my account.** I can see which content disappears, save my data first and check how to cancel an Apple subscription separately. I must confirm with my password and type DELETE before committing. Once the server confirms, my active data and sessions are removed, this device clears its saved previews, and I return to a guest screen. Other listeners retain their own accounts and replies.

**Use the app comfortably.** The account screens must remain usable with larger text, a small viewport and a screen reader. A failed request should give a clear next step. A destructive action must remain distinct from navigation or exporting.

## Operator stories

**Recover from data loss.** I can back up the development database to an encrypted file, restore it into a new directory, reapply recent account deletions and verify the result without touching the source. I can remove obsolete recovery records and expire old backups.

**Check a release.** I can check database readiness, request failures and latency without collecting emails, passwords or request bodies. Automated tests, a clean web build and a macOS iOS build workflow give me a repeatable baseline. Production email delivery, device checks, Apple signing, distribution and live deployment require separate release verification.

## How to try it

Run the Flutter app and development API using the root README. Use disposable accounts. The hosted preview at `/__dev/account` uses a fictional listener and a sample JSON file. All steps there stay in the preview.

### Recover access

1. From Sign in, choose **Forgot password?** Enter the address used at registration. The Flutter route is `/#/recover`. The app carries over an address already entered on the sign-in screen.
2. Enter the 12-character code and a new password of at least eight characters, up to 72 UTF-8 bytes. A valid code works once. After five unsuccessful checks or 15 minutes, request a new one.
3. Sign in again on each device. Previously authenticated requests require a new session. Existing offline media on a disconnected device can remain until its grant expires.

For live mail delivery, configure the API process with `RESEND_API_KEY` and `SIDEWAVE_MAIL_FROM` for a verified Resend sender. Keep both outside the app and repository. Without mail configuration the request returns 503 and explains that delivery is unavailable. Tests inject an in-process delivery substitute. No public endpoint displays a code.

The server limits requests to one per minute and four per hour per normalized address. It sends the same acknowledgement for registered and unknown addresses. A new accepted request replaces the previous code. The database stores its digest. Delivery runs asynchronously and a failed send invalidates that specific code. Before a live rollout, verify delivery, failure alerts, sender authorization and rate limits at the public gateway.

### Export data

From **Settings → Account and privacy → Export your data**, enter the current password and choose **Export JSON**. Resolve any pending library conflicts first. The browser downloads `Sidewave-data.json`. On iOS choose a destination in the share sheet. After JSON export, request each available recording separately with your password. MP3 and MP4 downloads contain the stored media, so prior edits to a recording remain in effect.

The versioned export contains the account profile, synced library, feedback, owned playlists and collaboration roles, follows and blocks, sent messages, comments, likes, alert references, submitted reports, clip metadata, membership history, device and download records, and current room participation times. It excludes secrets, other people's message text and internal review evidence. Guest preferences and device-only records stay on that device. Export files are readable by anyone you share them with.

### Delete an account

From **Settings → Account and privacy → Delete account**, review membership and save any files first. Cancel recurring Apple charges through Apple separately. Enter the password, type `DELETE` in uppercase, and choose **Delete account**. **Keep my account** dismisses the confirmation without submitting. **Delete permanently** sends the request once.

The server requires an active session, matching account and password for export, media or deletion. Five failed password checks cause a 15-minute wait. A committed deletion removes the listener's active records, including sessions, owned collaborative playlists, direct messages involving that account, comments, clips, grants, devices and Sidewave membership records. Replies by other listeners remain as independent comments. A remaining room participant can take over hosting. Deleting an account does not cancel Apple billing or retract files already shared with others.

This installation removes saved previews, clears the account's download index and returns to guest mode. If cleanup fails the app advises clearing local storage. Other offline devices may keep previously granted previews until expiry. Encrypted snapshots can retain older data. The [restore procedure](release.md) uses an opaque deletion reference to avoid reintroducing deleted accounts. It requires an up-to-date erasure list and a separate backup expiration schedule.

