# Phase 6 · Subscriptions

## Listener stories

**Choose a plan.** As a listener, I can compare Free, Individual and Duo. The iOS purchase screen shows Apple’s localized monthly price, renewal terms and subscription controls. I can dismiss a purchase or return later when approval is pending. My existing access stays unchanged until the server verifies the transaction.

**Keep access across devices.** When I sign into my Sidewave account on a second device, I see the same paid-through date and plan. Restore checks Apple purchases and resubmits eligible transactions. Purchases stay bound to the account that initiated them. Reopening the app retries unfinished transactions.

**Manage my membership.** I can open Apple’s subscription settings to change plans or turn off renewal. Cancellation preserves access through the paid term. A verified renewal extends the term. Expiration, refunds and revocation end access according to the signed transaction. Billing history shows the events for my account.

**Share Duo.** I can invite a second listener by exact community handle. The listener can accept or decline. Both of us can end sharing. A block or loss of the owner’s Duo entitlement ends shared access. The invited listener cannot change the owner’s billing settings or see their purchases.

**Listen to Plus content.** I can play a new original members-only audio selection while my account has access. The API checks entitlement before returning bytes, including range requests. The eight existing public samples remain available to all.

**Explore without charges.** A separate, explicitly enabled development mode lets me try these states without sending an order to Apple. The browser preview cannot grant App Store access.

## Acceptance checks

Verify purchase, cancellation, restore, pending and failed states, repeated and out-of-order deliveries, account mismatch, expiry, refund, grace period, Duo sharing and private audio denial. Check an actual purchase and restore with App Store Connect products and Sandbox Apple Accounts on iOS before release.

## Try the Flutter development build

From the project root, run the following in a POSIX shell with Flutter, Node 22 or 24 and the media tools described in the README.

```sh
flutter pub get
flutter build web --no-web-resources-cdn
cd backend
npm ci
SIDEWAVE_STORE=Demo npm start
```

Open http://127.0.0.1:8080 and sign in. Under **Settings → Membership** choose **Compare plans → Start Individual demo**. Open **Listen to Night Garden**. Return to membership to cancel renewal, renew, or simulate a refund or expiry. A demo period lasts 30 days. Canceling keeps the current period. Expiry or refund ends playback at the next access check. Restore reads the current server state in Demo.

To try Duo, use two signed-in browser profiles on the same server. Give each listener a community profile with a distinct handle. As the owner, start Duo and enter the other listener’s handle. In the second profile, open Membership or refresh it and accept. Verify access to the Plus track, then remove the listener as the owner. The next stream request should fail. Existing playback checks again every four seconds. Stream authorization cannot recall previously received bytes.

Guests retain an isolated sample interface. Floot provides a session-only walkthrough with a sample guest, a short demo arrangement and no Apple connection. Neither can grant server access. Real account state is in the Flutter development API.

## Apple setup before an iPhone test

1. Use a Mac with Xcode, the Runner project, iOS 15 or later and a signing team that owns the bundle ID. The configured ID is `app.sidewave.sidewave`. Adjust the project and `backend/helpers/appleStore.ts` together if that ID changes. Enable In-App Purchase on the app identifier and target.
2. In App Store Connect, create one auto-renewable subscription group with two monthly products. Use `app.sidewave.plus.individual.monthly` and `app.sidewave.plus.duo.monthly`. Put Duo at the higher service level. Complete localization, territory availability, pricing and contracts. Sidewave manages the second listener by account. Leave Apple Family Sharing off. Update both `SidewaveStore.swift` and the backend if product identifiers change.
3. Use a separate HTTPS test API with `SIDEWAVE_STORE=Sandbox` and the same account database for the client and App Store Server Notifications V2. Set the sandbox URL to `https://<test-host>/_api/apple/notifications`. Use the existing route handlers in a suitable HTTPS host. The included loopback server is for local development. Allow outgoing Apple certificate checks. The public trust root comes from [Apple PKI](https://www.apple.com/certificateauthority/AppleRootCA-G3.cer).
4. Run a debug build using `flutter run --debug --dart-define=SIDEWAVE_API=https://<test-host> -d <iphone-id>`. Use a Sandbox Apple Account and App Store Connect products. Local Xcode configuration receipts use a different trust chain. Release builds only initiate purchases when configured for Production.
5. Sign in, verify localized prices and monthly terms, cancel the Apple sheet, then complete a test purchase. Verify the account and history on a second device. Retry with the wrong Sidewave account, restore with the correct one and check that a restart retries an unfinished purchase. Test a delayed approval, renewal, plan switch, billing retry with grace, cancellation, refund and expiry. Verify cancellation preserves the paid term and Apple notification redelivery creates no duplicate event. Record evidence from both the device and the sandbox notification history.

## Boundaries and release checks

The default mode is Disabled. Demo is rejected under `NODE_ENV=production`. A production verifier needs `SIDEWAVE_STORE=Production`, numeric `APPLE_APP_ID` and the production V2 notification URL. Never direct production notifications or real customers to a demo server. Keep production and sandbox databases and hosts separate.

The database stores each listener’s random app account token, current term per original transaction, event identifiers and a Duo link. It stores no card data or raw signed purchases. The client submits the signed transaction, waits for verification and then finishes it. A pending approval provides no access. The server checks the signed environment, bundle, supported product and account ownership before granting access. Renewal and grace information comes from signed notifications. Missing events can leave the renewal display stale. Reconcile missed events with Apple's notification history before launch.

The automated checks cover application logic with simulated StoreKit responses, decoded event fixtures, rejection of invalid signed data, and a browser flow against the development database. This Linux build has no verified Apple purchase, production transaction, device signing or iOS compilation. Before launch complete the device checklist, add final privacy and subscription terms links, deploy the HTTPS service with durable storage, and validate production notification monitoring.
