# Phase 21 · Social listening

## Listener stories

- I can feature a mix on my profile by choosing tracks or copying a personal playlist. I can preview the audience and remove the mix later.
- I can browse listener picks, see tracks we both chose, filter to people I follow, play a mix and heart it for later.
- I can open a listener’s profile, follow them, share a link, and see recent activity from mutual friends who choose to share it.
- I can keep a copy of a mix in my own library or start a separate collaborative playlist.
- I can invite a specific mutual friend as a viewer or editor, review the role before accepting, decline, or cancel an outstanding invitation.
- My private listening history, unpublished drafts and playlist membership stay out of discovery.

## Try it with two listeners

1. Sign in and set up a listener profile. Open **Home → Listener mixes** or go to `/#/home/listeners/discover`. Choose **Feature a mix**, enter a title and choose up to 12 songs. **Copy from playlist** starts with the first 12 available songs. Reorder the selection with the up arrows, check the audience and tap **Feature on profile**.
2. From a second account, look up the mix by title, name or handle. Discover shows public, listed profiles. For private or unlisted profiles, an approved follower can use **Following**. A shared link still checks access. Heart the mix to find it under **Liked**. Play it, save your own copy or start a shared copy.
3. Follow each other and allow messages. The owner can open **Library → Shared playlists**, select the shared copy and choose **Invite friends**. Pick a mutual friend and choose **Viewer** or **Editor**. The friend can accept or decline in the envelope at the top of **Listener mixes**. The sender can cancel in **Sent**. Unanswered invitations expire after 24 hours.
4. Edit the shared copy as an editor and return to the featured mix. Its order stays the same. To withdraw the original, open **Edit featured mix → Remove featured mix**. Copies already saved by other listeners remain separate.
5. In **Friend activity**, turn on sharing if you want mutual friends to hear your recent picks. The activity queue uses distinct songs from the last 24 hours. This control is independent of featuring a mix.

## Privacy and scope

Each profile has one current featured mix. Only its title and selected songs are published. Discovery ranks overlapping featured tracks first, then recent updates. It does not use private playlists or listening history. Publishing checks the profile revision in case the audience changed during editing. Removed catalog tracks are omitted. Blocking hides mixes and cancels outstanding invitations between the two people.

Playlist invitations are in-app only. An accepted invitation creates a separate membership. Manage existing members in the shared playlist. The standalone Floot browser demo uses fictional listeners, sample invitations and browser storage. It never contacts another listener or updates a Flutter account.

## Verification

Run `flutter analyze`, `flutter test` and `bash test/review.sh` at the project root. Run `npm run check` and `npm test` from `backend`. Section 22 in [the screen index](screens.md) covers fourteen views with sample profiles and playlists.

For a browser integration test, install Playwright, build Flutter web and start the API with a disposable local database as described in the [server guide](../backend/README.md). Run `node test/browser/mixes.cjs` from the root in a second shell. Set `CHROMIUM_PATH` and `PORT` as needed. The test creates two accounts on the loopback server, publishes a mix, plays a track, likes the mix, shares a copy, accepts an editor invitation and checks that editing the copy leaves the original intact.

To run the guest demo locally, serve the extracted folder with `python3 -m http.server 8957 --bind 127.0.0.1` and open http://127.0.0.1:8957/floot/socialmix.html. Device testing of the native share sheet, VoiceOver and background audio still requires a physical iPhone.

