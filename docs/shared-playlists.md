# Phase 3 · Collaborative playlists

## User stories and acceptance criteria

**As a playlist owner**, I want to start a shared playlist in Library or copy the visible tracks of an existing playlist, so I can invite friends while keeping my private collection intact.

- Start empty or choose a personal playlist. Changes to the shared copy never change the source. Nothing from another account is imported.
- Choose Editor or Viewer. Generate a single-use invitation code, copy it and share it yourself. The app never sends a message. Pending codes can be cancelled and expire in 24 hours.
- Change a member's role or remove them. Only the owner can manage invitations and access, or delete the playlist. Confirm destructive actions.

**As a collaborator**, I want to enter a code in Library, see who has access, play the tracks and make only the edits my role allows.

- A viewer can listen and leave. An editor can also rename the playlist and add, remove or reorder tracks. Neither can grant access.
- Invalid, reused, cancelled and expired invitations do not reveal playlist details. The server derives identity from the signed-in session. Guests see a sign-in prompt.
- Open playlists refresh periodically. Reject stale edits and show the latest saved version before retry. A removed member loses server access immediately. Never include invitation codes or email addresses in playlist responses.

**As a listener using two devices**, I want simultaneous edits to preserve the winning order. Test distinct sessions, concurrent saves and a race to redeem one code. Verify that signing out and switching accounts do not expose shared content.
