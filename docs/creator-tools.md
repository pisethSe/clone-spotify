# Phase 5 · Creator tools

## User stories and acceptance checks

**Record a take.** As a signed-in creator, I can record audio or video, or select a recording from my device. The app asks for the microphone or camera only when I use it. I can stop, discard or retry after a permission error. A guest can still explore the sample editor without granting device access.

**Save privately.** I can review a recording before sending it to the development server. New uploads are private drafts. The server checks the file contents, size, duration and decodability, strips embedded metadata and normalizes playback media. Failed uploads can be retried. The app never publishes a draft on my behalf.

**Edit and publish.** I can play the draft, select an excerpt, choose cover art and a sticker, name it and add a caption. I can save these edits and my planned audience privately, close the editor and resume later. I review my selection and choose Only me, Followers only or Community. Only me is the default. Sharing requires a community profile. Publishing permanently trims away the unselected media. A stale edit from another device must fail.

**Control access.** I can find my saved drafts and releases, change a published clip’s audience or delete it. An approved follower can play a followers-only clip. A pending or removed follower cannot. A block in either direction overrides sharing. Each playback request, including range requests, checks the current account and audience. Previously delivered bytes cannot be recalled.

**Listen and report.** As a community member, I can find eligible clips, play them, and report a concern. An administrator can review reported media, dismiss a report or remove the clip. Other listeners cannot access the review queue. Removal and deletion revoke new playback and erase stored media.

## Verification plan

Exercise the full flow with separate accounts, including pending requests, revocation, blocks, failed media validation, duplicate sends, invalid edits, private drafts, reporting, removal and deletion. Verify the Flutter web flow and run the complete client and server test suites. Check physical camera and microphone behavior on iOS before release.

