# Phase 8 · Release checks

## What was verified

The development build passed Flutter analysis, 123 Flutter tests, the web release build, TypeScript checks and 55 backend tests. The account widget tests check labels and iOS tap target sizes. At 320 × 568 with 165% text scale, the bottom actions remain reachable. In a 393 × 852 browser, a disposable listener requested a code through a local mail substitute, changed the password, lost the old session, signed in again, exported a saved item, canceled deletion, confirmed deletion and continued as a guest. No message left the test process.

Run these commands from the extracted Flutter root. Use Flutter 3.50.1, Node 22 or 24 and FFmpeg with the codecs in the README.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build web --no-pub --no-web-resources-cdn
cd backend
npm ci
npm run check
npm test
npm run bench
```

The benchmark starts a temporary loopback server using an in-memory database, discards five warmups, and measures 50 sequential requests per route, including JSON parsing. In one Linux run the health route had a 1.04 ms median and a 1.70 ms 95th percentile. Catalog had a 2.24 ms median and a 9.36 ms 95th percentile. These timings only characterize this local fixture. Before launch, profile rendering, memory, startup, battery and network performance on representative iPhones. Repeat backend performance tests under expected traffic with realistic library and upload sizes.

## Health, monitoring and retention

- `GET /_api/health` checks that the account migration is available. Look for `ready` and HTTP 200. A 503 means the database needs attention.
- Each minute with API traffic, the development process logs a `sidewave.api` event containing request count, client and server errors, requests lasting at least one second, mean duration and a p95 latency bucket. Counts reset after each interval. No request bodies, account IDs, addresses or individual routes appear in this event.
- `sidewave.maintenance.failed`, `sidewave.recovery.delivery_failed` and `sidewave.recovery.cleanup_failed` flag failures. In production, connect readiness, error rates, latency, delivery and backup freshness to a monitored service. Check alerts by exercising each failure path in staging.
- Startup and a 15-minute timer clear expired sessions, invites and download grants, stale rooms, used-up or expired reset codes, old request counters and login attempts. The database keeps random erasure references for 35 days to cover the 30-day restore window.
- Schedule the encrypted backup and erasure list jobs outside this development process. Set a daily expiration job for **every** backup directory. The local API timer never removes backup files. Ensure other copies and mail-provider data follow the approved retention policy.

## Encrypted backup and restore drill

Use a development database already migrated through 008. Stop its server before opening it with the command line tool. Work in `backend`. Set `SIDEWAVE_DATA` to the existing database directory, which defaults to `.data`. Provide a randomly generated secret of at least 32 characters via `SIDEWAVE_BACKUP_KEY` from a secret manager. Keep the key separate from all backups. Choose a private backup directory outside the database and source tree. Set `BACKUP_DIR` to that path.

```sh
npm run vault -- backup "$BACKUP_DIR"
npm run vault -- erasures "$BACKUP_DIR"
```

Each command prints a different file path. The tool uses scrypt and AES-256-GCM for the compressed database and the separate deletion list. Protect both files. Place a current erasure list in independent storage after each deletion and again before a planned restore. A list generated before a later deletion cannot identify that deletion. If that history is incomplete, keep the restore offline until deletion records have been reconciled. For production, use durable independent erasure recording and a managed database backup service.

Set `SNAPSHOT` and `ERASURE_LIST` to the two selected file paths. Choose an unused directory name under an existing private parent for `RESTORED_DIR`. Use the same key. The command checks the encrypted records, requires a snapshot at most 30 days old and an erasure list from the same database created after the snapshot within the last day. It refuses to overwrite an existing directory.

```sh
npm run vault -- restore "$SNAPSHOT" "$ERASURE_LIST" "$RESTORED_DIR"
SIDEWAVE_DATA="$RESTORED_DIR" PORT=8091 npm start
```

Check readiness on port 8091. Sign in to a retained test account and confirm its library. Verify deleted accounts are absent, old sessions and reset codes fail, and rooms and invitation links have been cleared. The tool reapplies account erasures. An older snapshot can still roll back subsequent password changes, edits and billing state. Reconcile them before any cutover. Stop the test instance afterwards. Keep the source database untouched during the drill.

Run `npm run vault -- prune "$BACKUP_DIR"` on the authorized schedule. This removes authenticated Sidewave backup files older than 30 days. A wrong key or a corrupt file can interrupt pruning. Monitor failures and confirm expiration independently. The CLI loads backups into memory and is intended for a small development database.

## iOS and production release gates

The included GitHub Actions workflow assumes the extracted `sidewave` directory is the repository root. Its final job is an unsigned compilation on macOS with a deliberately invalid API host. The workflow has no distribution credentials. The iOS property lists and manifest resource references were checked on Linux. The workflow and Xcode build still need a macOS run.

1. Confirm app name, icon, version, bundle ID, team, provisioning, Keychain, background audio and camera and microphone purpose strings in Xcode. Inspect the archive privacy report. Reconcile the draft manifest in `ios/Runner/PrivacyInfo.xcprivacy`, all SDK declarations, the actual services, privacy policy, retention terms and App Store Connect disclosures.
2. Configure a reachable staging HTTPS API. The Node loopback server rotates its local signing key at startup. Production needs managed PostgreSQL, private media storage, reliable mail delivery, rate limits, stable server-managed secrets, restricted operator access, monitoring, restore drills and a rollback plan. Confirm export, erasure and recovery against the target deployment.
3. Run on a physical iPhone. Try VoiceOver, large Dynamic Type, Reduce Motion, soft keyboard, interruption and reconnect. Exercise JSON and media sharing with Save to Files, cancellation, failed storage cleanup, revoked sessions and offline playback. Test the camera, microphone, notification permissions, headset, lock screen and background audio.
4. Complete the [Apple sandbox checklist](subscriptions.md), including renewals, revocations, restore, billing after account deletion and server notifications. Confirm the catalog and artwork are cleared for the intended distribution.
5. After signing and staging verification, build a release archive using the intended HTTPS origin with `flutter build ipa --release --dart-define=SIDEWAVE_API="$API_ORIGIN"`. Validate the archive and run TestFlight acceptance. Prepare screenshots, age rating, support and privacy URLs, review access, subscription disclosures and moderation instructions. App Review, publication and production cutover are separate decisions.

