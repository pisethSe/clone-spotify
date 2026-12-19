# Phase 4 · Listener community

## Listener stories

**Choose how I appear.** I can opt into the community with a unique handle, a public display name and a short bio. I can keep my profile out of general discovery, require approval for new followers and choose who may message me. No account email or private library data is included in a public profile.

**Connect with listeners.** I can find listeners by name or handle, request access to private profiles, accept or decline requests, and remove followers. I can see who follows me and who I follow. A nonlisted listener can still be found by exact handle. Existing approved followers keep access when privacy changes.

**Exchange messages.** I can open the inbox, see unread conversations, open a thread, load earlier messages and send text. The default allows messages between mutual followers. Both participants must permit messages. A third listener cannot access the conversation. A failed send leaves the draft available for retry.

**Discuss episodes.** I can comment on a podcast episode, reply to a comment, like it and delete my own contributions. Discussion text, display names and handles are visible to other signed-in community members, including on private profiles. Replies stay on their parent episode.

**Manage updates.** I can see in-app activity for follow requests, follows, approvals, messages, likes and replies, mark updates read and disable new activity notifications. Turning off notifications leaves the inbox and request list available.

**Control contact.** I can report a profile, a visible comment or a message I received. Reports go to a private review queue. I can block another listener, removing both follow relationships, hiding our conversation and contributions from each other, and preventing new social contact. Unblocking restores visibility of old messages without restoring follows. Shared playlist memberships have separate owner controls.

**Moderate reports.** An administrator can review submitted evidence, mark a report reviewed or dismissed, and remove reported comments. Ordinary listeners cannot fetch the queue or change report status. No messages leave the app.

## Verification plan

Use isolated listener accounts to check consent, search visibility, request decisions, unread state, delivery permissions, message retry, comment ownership, reports, blocks, notification preferences and account isolation. Run the Flutter suite and web build, and exercise both client implementations against a disposable database. Native push notifications, media attachments and production deployment remain later work.
