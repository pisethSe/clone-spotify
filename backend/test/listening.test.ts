import test, { after, beforeEach } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import superjson from "superjson";
import { sql } from "kysely";
process.env.SIDEWAVE_DATA = "memory://";
process.env.JWT_SECRET = randomUUID() + randomUUID();
const { db } = await import("../helpers/db");
const { resolveApi } = await import("../routes");
after(() => db.destroy());
const path = "account/rooms";
function request(cookie: string, route: string, data?: object, extra: Record<string, string> = {}) {
  return resolveApi(
    new Request("http://localhost/_api/" + route, {
      method: data ? "POST" : "GET",
      headers: { cookie, "content-type": "application/json", ...extra },
      body: !data ? undefined : route.startsWith("auth/") ? superjson.stringify(data) : JSON.stringify(data),
    }),
  );
}
async function listener(profile = false) {
  const handle = "sw" + randomUUID().slice(0, 8);
  const r = await request("", "auth/register_with_password", {
    displayName: handle,
    email: handle + "@example.test",
    password: randomUUID(),
  });
  assert.equal(r.status, 200);
  const { user } = superjson.parse<{ user: { id: number } }>(await r.text());
  const cookie = r.headers.get("set-cookie")!.split(";")[0];
  async function call(data?: object, status = 200, route = path) {
    const res = await request(cookie, route, data);
    const value = (await res.json()) as any;
    assert.equal(res.status, status, JSON.stringify(value).slice(0, 140));
    return value;
  }
  if (profile)
    await call(
      {
        action: "profile",
        name: handle,
        handle,
        revision: 0,
        private: true,
        bio: "",
        alerts: true,
        listed: false,
        messages: "mutual",
      },
      200,
      "account/social",
    );
  return {
    handle,
    cookie,
    call,
    id: user.id,
    audio: (range?: string) => request(cookie, "account/plus.wav", undefined, range ? { range } : {}),
  };
}
const synced = { action: "sync" };
const start = { action: "create", track: "violet-skies" };
const command = (r: any, action: string, extra: object = {}) => ({
  room: r.id,
  revision: r.revision,
  action,
  ...extra,
});
const devices = "account/devices";
test("device registration, consent and ownership are scoped to one account", async () => {
  const a = await listener(),
    b = await listener();
  const id = randomUUID(),
    post = (action: string, extra: object = {}, status = 200) =>
      a.call({ action, id, ...extra }, status, devices);
  assert.equal((await request("", devices, { action: "check", id })).status, 401);
  await post("register", { label: " " }, 400);
  const added = await post("register", { label: "My iPhone" });
  assert.equal(added.devices[0].alerts, false);
  assert.equal((await post("alerts", { enabled: true })).devices[0].alerts, true);
  assert.equal((await post("register", { label: "Browser" })).devices.length, 1);
  assert.equal((await post("rename", { label: "Office" })).devices[0].label, "Office");
  assert.deepEqual((await b.call({ action: "check", id }, 200, devices)).devices, []);
  await b.call({ action: "remove", id }, 404, devices);
  await b.call({ action: "grant", id, track: start.track }, 404, devices);
  assert.equal((await post("alerts", { enabled: false })).devices[0].alerts, false);
});
test("grants are renewable, time-limited and revoked with their device", async () => {
  const a = await listener(),
    id = randomUUID(),
    track = start.track;
  const post = (action: string, extra: object = {}, status = 200) =>
    a.call({ action, id, ...extra }, status, devices);
  await post("register", { label: "Browser" });
  await post("grant", { track: "plus" }, 404);
  const grant = await post("grant", { track });
  assert.equal(grant.download.hash.length, 64);
  assert.ok(grant.download.size > 1500);
  assert.ok(Math.abs(Date.parse(grant.grants[0].expires) - Date.now() - 604800000) < 10000);
  await sql`UPDATE sidewave_downloads SET expires=now()-interval '1 second' WHERE device=${id}`.execute(db);
  assert.deepEqual((await post("check")).grants, []);
  assert.equal((await post("grant", { track })).grants.length, 1);
  await sql`UPDATE sidewave_tracks SET published=false WHERE id=${track}`.execute(db);
  try {
    await post("grant", { track }, 404);
    assert.deepEqual((await post("check")).grants, []);
  } finally {
    await sql`UPDATE sidewave_tracks SET published=true WHERE id=${track}`.execute(db);
  }
  assert.deepEqual((await post("forget", { track })).grants, []);
  await post("grant", { track });
  const empty = await post("remove");
  assert.deepEqual(empty.devices, []);
  assert.deepEqual(empty.grants, []);
});
test("codes admit members only, allow collaborative adds and reject stale playback edits", async () => {
  const a = await listener(),
    b = await listener(),
    c = await listener();
  assert.equal((await request("", path, synced)).status, 401);
  await a.call({ ...start, track: "not-a-release" }, 404);
  const { room: r } = await a.call(start);
  assert.equal(r.host, a.id);
  assert.equal(r.queue[0].id, start.track);
  await c.call(command(r, "play"), 404);
  await c.call({ action: "join", code: "BADD" }, 400);
  const { room: s } = await b.call({ action: "join", code: r.code.toLowerCase() });
  assert.equal(s.code, null);
  assert.equal(s.people.length, 2);
  await b.call(start, 409);
  await b.call(command(s, "play"), 403);
  await b.call(command(s, "end"), 403);
  const { room: t } = await b.call(command(s, "add", { track: "blue-hour" }));
  assert.equal(t.queue.length, 2);
  await a.call(command(r, "pause"), 409);
  await a.call(command(t, "delete", { index: 0 }), 409);
  const u = (await a.call(command(t, "select", { index: 1 }))).room;
  assert.equal(u.index, 1);
  const v = (await a.call(command(u, "delete", { index: 0 }))).room;
  assert.equal(v.index, 0);
  assert.equal(v.queue[0].id, "blue-hour");
  await a.call(command(v, "transfer", { listener: c.id }), 409);
  const w = (await a.call(command(v, "transfer", { listener: b.id }))).room;
  assert.equal(w.code, null);
  await a.call(command(w, "play"), 403);
  await b.call(command(w, "end"));
  assert.equal((await a.call(synced)).room, null);
  await c.call({ action: "join", code: r.code }, 404);
});
test("room clock advances between tracks, pauses and stops at queue end", async () => {
  const a = await listener();
  let r = (await a.call(start)).room;
  const edit = async (action: string, extra: object = {}) => {
    r = (await a.call(command(r, action, extra))).room;
  };
  await edit("add", { track: "blue-hour" });
  await edit("seek", { ms: 4200 });
  await edit("play");
  await sql`UPDATE sidewave_rooms SET anchor=now()-interval '2 seconds' WHERE id=${r.id}`.execute(db);
  r = (await a.call(synced)).room;
  assert.equal(r.index, 1);
  assert.ok(r.position >= 375 && r.position < 2000);
  await edit("pause");
  assert.equal((await a.call(synced)).room.position, r.position);
  await edit("play");
  await sql`UPDATE sidewave_rooms SET anchor=now()-interval '12 seconds' WHERE id=${r.id}`.execute(db);
  r = (await a.call(synced)).room;
  assert.equal(r.playing, false);
  assert.equal(r.position, 0);
});
test("short reconnects preserve hosting, disconnection transfers the room and leave removes access", async () => {
  const a = await listener(),
    b = await listener(),
    r = (await a.call(start)).room;
  await b.call({ action: "join", code: r.code });
  assert.equal((await a.call(synced)).room.host, a.id);
  await sql`UPDATE sidewave_participants SET seen=now()-interval '19 seconds' WHERE listener=${a.id}`.execute(
    db,
  );
  assert.equal((await b.call(synced)).room.host, b.id);
  assert.equal((await a.call(synced)).room.host, b.id);
  await b.call({ action: "leave", room: r.id });
  assert.equal((await b.call(synced)).room, null);
  assert.equal((await a.call(synced)).room.host, a.id);
  await sql`UPDATE sidewave_rooms SET touched=now()-interval '91 seconds' WHERE id=${r.id}`.execute(db);
  assert.equal((await a.call(synced)).room, null);
});
test("blocking ends shared presence and prevents rejoining", async () => {
  const a = await listener(true),
    b = await listener(true),
    r = (await a.call(start)).room;
  await b.call({ action: "join", code: r.code });
  await a.call({ action: "block", who: b.id }, 200, "account/social");
  assert.equal((await b.call(synced)).room, null);
  await b.call({ action: "join", code: r.code }, 404);
  assert.equal((await a.call(synced)).room.people.length, 1);
});

test("votes stay with queue occurrences across promotion and removal", async () => {
  const a = await listener(),
    b = await listener(),
    c = await listener();
  await a.call({ ...start, upcoming: ["unknown"] }, 404);
  await a.call({ ...start, upcoming: Array(40).fill(start.track) }, 400);
  const r = (await a.call({ ...start, upcoming: ["blue-hour", start.track] })).room;
  const vote = { room: r.id, action: "vote", entry: r.queue[2].entry };
  assert.notEqual(vote.entry, r.queue[0].entry);
  await b.call(vote, 404);
  await b.call({ action: "join", code: r.code });
  await b.call({ ...vote, entry: r.queue[0].entry }, 409);
  const v = (await b.call(vote)).room;
  assert.equal(v.queue[2].votes, 1);
  assert.equal(v.queue[2].voted, true);
  assert.equal(v.revision, r.revision);
  assert.equal((await a.call(synced)).room.queue[2].voted, false);
  assert.equal((await b.call(vote)).room.queue[2].votes, 0);
  await b.call(vote);
  const move = command(r, "moveNext", { index: 2 });
  await b.call(move, 403);
  const m = (await a.call(move)).room;
  assert.equal(m.queue[1].entry, vote.entry);
  assert.equal(m.queue[1].votes, 1);
  await a.call(move, 409);
  const d = (await a.call(command(m, "delete", { index: 1 }))).room;
  assert.equal(d.queue[1].votes, 0);
  await b.call(vote, 409);
  await c.call(start);
  await c.call({ ...vote, entry: d.queue[1].entry }, 404);
});
test("a live reaction is local to a room, expires, and doesn't race playback", async () => {
  const a = await listener(),
    b = await listener();
  const r = (await a.call(start)).room;
  const pulse = { action: "react", room: r.id, reaction: "fire" };
  await b.call(pulse, 404);
  await b.call({ action: "join", code: r.code });
  await b.call({ ...pulse, reaction: "other" }, 400);
  await b.call(pulse);
  await b.call(pulse, 429);
  const p = (await a.call(command(r, "play"))).room.people.find((p: any) => p.id === b.id);
  assert.equal(p.reaction, "fire");
  assert.equal(p.votes, undefined);
  await sql`UPDATE sidewave_participants SET reacted_at=now()-interval '7 seconds' WHERE listener=${b.id}`.execute(
    db,
  );
  assert.equal((await a.call(synced)).room.people.find((p: any) => p.id === b.id).reaction, null);
});
test("queue invitations require consent, preserve first occurrence order and grant only the offered role", async () => {
  const a = await listener(),
    b = await listener(),
    c = await listener(),
    d = await listener();
  const r = (await a.call({ ...start, upcoming: ["blue-hour", start.track] })).room;
  const invite = command(r, "invite", { name: "Evening", role: "viewer" });
  await a.call(invite, 409);
  for (const l of [b, c]) await l.call({ action: "join", code: r.code });
  await b.call(invite, 403);
  const sent = (await a.call(invite)).room;
  assert.equal(sent.pending, 2);
  assert.equal(sent.offer, null);
  await a.call({ ...invite, revision: sent.revision }, 409);
  const offer = (await b.call(synced)).room.offer;
  assert.equal(offer.role, "viewer");
  const accept = { action: "accept", room: r.id, offer: offer.id };
  await d.call({ action: "join", code: r.code });
  await d.call(accept, 409);
  await b.call({ ...accept, role: "editor" }, 400);
  await c.call({ ...accept, action: "decline" });
  await c.call(accept, 409);
  assert.equal((await b.call(accept)).room.offer, null);
  await b.call(accept, 409);
  await a.call(command(sent, "end"));
  const members =
    await sql`SELECT user_id,role FROM sidewave_playlist_members WHERE playlist_id=${offer.id}`.execute(db);
  assert.deepEqual(members.rows, [{ userId: b.id, role: "viewer" }]);
  assert.deepEqual(
    (
      await sql<{
        trackId: string;
      }>`SELECT track_id FROM sidewave_playlist_items WHERE playlist_id=${offer.id} ORDER BY position`.execute(
        db,
      )
    ).rows.map((t) => t.trackId),
    [start.track, "blue-hour"],
  );
});
test("friend feed requires consent and both approvals, excludes pre-consent activity, blocks and revoked shares", async () => {
  const a = await listener(true),
    b = await listener(true),
    c = await listener();
  const path = "account/friend-activity";
  const get = () => a.call({ action: "get" }, 200, path);
  const enable = { action: "set", enabled: true };
  await c.call(enable, 409, path);
  assert.equal((await get()).enabled, false);
  await sql`INSERT INTO sidewave_follows VALUES(${a.id},${b.id},true),(${b.id},${a.id},false)`.execute(db);
  const plays = async (when: number) => {
    await sql`INSERT INTO sidewave_listener_state(user_id,data) VALUES(${b.id},${JSON.stringify({ plays: ["violet-skies", "blue-hour"].map((releaseId, i) => ({ releaseId, playedAt: new Date(when - i * 1000).toISOString() })) })}::jsonb) ON CONFLICT(user_id) DO UPDATE SET data=excluded.data`.execute(
      db,
    );
  };
  await plays(Date.now() - 60000);
  await b.call(enable, 200, path);
  assert.deepEqual((await get()).activity, []);
  await sql`UPDATE sidewave_follows SET accepted=true WHERE follower=${b.id}`.execute(db);
  assert.deepEqual((await get()).activity, []);
  await plays(Date.now());
  await b.call(enable, 200, path);
  const { activity } = await get();
  assert.equal(activity.length, 1);
  assert.equal(activity[0].track, "violet-skies");
  assert.deepEqual(Object.keys(activity[0]).sort(), ["handle", "name", "playedAt", "title", "track"]);
  await sql`INSERT INTO sidewave_blocks(actor,target) VALUES(${b.id},${a.id})`.execute(db);
  assert.deepEqual((await get()).activity, []);
  await sql`DELETE FROM sidewave_blocks WHERE actor=${b.id}`.execute(db);
  await b.call({ action: "set", enabled: false }, 200, path);
  assert.deepEqual((await get()).activity, []);
  await b.call(enable, 200, path);
  assert.deepEqual((await get()).activity, []);
});

test("leaving drops a vote and invitation even if the same listener rejoins", async () => {
  const a = await listener(),
    b = await listener();
  const r = (await a.call({ ...start, upcoming: ["blue-hour"] })).room;
  const join = { action: "join", code: r.code };
  await b.call(join);
  await b.call({ action: "vote", entry: r.queue[1].entry, room: r.id });
  await a.call(command(r, "invite", { name: "Blue evenings", role: "editor" }));
  const { offer } = (await b.call(synced)).room;
  await b.call({ action: "leave", room: r.id });
  const again = (await b.call(join)).room;
  assert.equal(again.offer, null);
  assert.equal(again.queue[1].votes, 0);
  await b.call({ action: "accept", room: r.id, offer: offer.id }, 409);
  const owner = (await a.call(synced)).room;
  assert.equal(owner.pending, 0);
  await a.call(command(owner, "invite", { name: "Evening mix", role: "editor" }));
  const { offer: second } = (await b.call(synced)).room;
  await b.call({ action: "accept", room: r.id, offer: offer.id }, 409);
  await b.call({ action: "accept", room: r.id, offer: second.id });
  const lists = await b.call(undefined, 200, "account/shared");
  assert.deepEqual(
    lists.playlists.map((p: any) => [p.name, p.role]),
    [["Evening mix", "editor"]],
  );
});

test("activity feed expires and filters future events and non-catalog IDs", async () => {
  const a = await listener(true),
    b = await listener(true);
  const path = "account/friend-activity";
  const res = await request("", path, { action: "get" });
  assert.equal(res.status, 401);
  await b.call({ action: "set", enabled: true }, 200, path);
  await sql`UPDATE sidewave_profiles SET share_plays_since=now()-interval '2 days' WHERE user_id=${b.id}`.execute(
    db,
  );
  await sql`INSERT INTO sidewave_follows VALUES(${a.id},${b.id},true),(${b.id},${a.id},true)`.execute(db);
  const plays = [
    { releaseId: start.track, playedAt: new Date(Date.now() - 86460000).toISOString() },
    { releaseId: "unknown", playedAt: new Date().toISOString() },
    { releaseId: start.track, playedAt: new Date(Date.now() + 120000).toISOString() },
  ];
  await sql`INSERT INTO sidewave_listener_state(user_id,data) VALUES(${b.id},${JSON.stringify({ plays })}::jsonb)`.execute(
    db,
  );
  assert.deepEqual((await a.call({ action: "get" }, 200, path)).activity, []);
});
