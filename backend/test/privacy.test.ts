import test, { after } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { mkdtemp, rm, readFile, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { PGlite } from "@electric-sql/pglite";
import { sql } from "kysely";
import superjson from "superjson";
process.env.SIDEWAVE_DATA = "memory://";
process.env.JWT_SECRET = randomUUID() + randomUUID();
delete process.env.RESEND_API_KEY;
const { resolveApi } = await import("../routes");
const { db, database } = await import("../helpers/db");
const { maintain, ApiMetrics } = await import("../helpers/operations");
const { recoveryHandler } = await import("../helpers/recovery");
const { backup, restore, prune } = await import("../helpers/vault");
after(() => db.destroy());

function request(route: string, data?: object, cookie = "", owner?: number) {
  const headers: Record<string, string> = { cookie, "content-type": "application/json" };
  if (owner) headers["X-Sidewave-Account"] = String(owner);
  return new Request("http://localhost/_api/" + route, {
    method: data ? "POST" : "GET",
    headers,
    body: data ? (route.startsWith("auth/") ? superjson.stringify(data) : JSON.stringify(data)) : undefined,
  });
}
const recover = "account/recovery";
async function fixture() {
  const email = randomUUID() + "@example.test",
    password = randomUUID();
  const result = await resolveApi(
    request("auth/register_with_password", { email, password, displayName: "Listener" }),
  );
  assert.equal(result.status, 200);
  const { user } = superjson.parse<{ user: { id: number } }>(await result.text());
  const id = user.id;
  const cookie = result.headers.get("set-cookie")!.split(";")[0];
  const call = (data: object, owner = id) => resolveApi(request("account/privacy", data, cookie, owner));
  const session = () => resolveApi(request("auth/session", undefined, cookie));
  const issue = async () => {
    let sent = "";
    const post = recoveryHandler(async (address, code) => {
      assert.equal(address, email);
      sent = code;
    });
    const start = await post(request(recover, { action: "request", email }));
    assert.equal(start.status, 200);
    assert.match(sent, /^[0-9A-F]{12}$/);
    return { post, start, sent };
  };
  return { id, email, password, call, session, issue };
}
test("recovery is generic, single-use and closes prior sessions", async () => {
  const a = await fixture();
  assert.equal((await resolveApi(request(recover, { action: "request", email: a.email }))).status, 503);
  const { post, start, sent } = await a.issue();
  const other = await post(request(recover, { action: "request", email: "unknown@example.test" }));
  assert.deepEqual(await start.json(), await other.json());
  const row = (
    await sql<{ digest: string }>`SELECT digest FROM sidewave_recovery WHERE owner=${a.id}`.execute(db)
  ).rows[0];
  assert.notEqual(row.digest, sent);
  const password = randomUUID(),
    data = { action: "reset", email: a.email.toUpperCase(), code: sent, password };
  assert.equal((await post(request(recover, data))).status, 200);
  assert.equal((await post(request(recover, data))).status, 400);
  assert.equal((await a.session()).status, 401);
  assert.equal(
    (await resolveApi(request("auth/login_with_password", { email: a.email, password }))).status,
    200,
  );
});
test("expired codes fail and maintenance clears recovery records", async () => {
  const a = await fixture();
  const { post, sent } = await a.issue();
  await sql`UPDATE sidewave_recovery SET expires=now()-interval '1 second' WHERE owner=${a.id}`.execute(db);
  assert.equal(
    (await post(request(recover, { action: "reset", code: sent, email: a.email, password: randomUUID() })))
      .status,
    400,
  );
  await maintain();
  assert.equal((await sql`SELECT 1 FROM sidewave_recovery WHERE owner=${a.id}`.execute(db)).rows.length, 0);
  assert.equal((await a.session()).status, 200);
});
test("recovery resend cooldown preserves the first request", async () => {
  const a = await fixture();
  const { sent } = await a.issue();
  let deliveries = 0;
  const post = recoveryHandler(async () => {
    deliveries++;
  });
  await post(request(recover, { action: "request", email: a.email }));
  assert.equal(deliveries, 0);
  assert.equal(
    (await post(request(recover, { action: "reset", code: sent, email: a.email, password: randomUUID() })))
      .status,
    200,
  );
});
test("export contains owned records and clips, excluding other listeners and login data", async () => {
  const a = await fixture(),
    b = await fixture(),
    input = { action: "export", password: a.password };
  assert.equal((await resolveApi(request("account/privacy", input))).status, 401);
  assert.equal((await a.call(input, b.id)).status, 403);
  assert.equal((await a.call({ ...input, password: "wrong" })).status, 403);
  await sql`INSERT INTO sidewave_profiles(user_id,handle,name) VALUES(${a.id},'ada_test','Ada'),(${b.id},'ben_test','Ben')`.execute(
    db,
  );
  await sql`INSERT INTO sidewave_messages(sender,recipient,body,nonce) VALUES(${a.id},${b.id},'Hello',gen_random_uuid()),(${b.id},${a.id},'Other author',gen_random_uuid())`.execute(
    db,
  );
  const clip = (
    await sql<{
      id: number;
    }>`INSERT INTO sidewave_clips(owner,nonce,fingerprint,kind,duration_ms,media) VALUES(${a.id},gen_random_uuid(),'hidden','audio',2000,decode('616263','hex')) RETURNING id`.execute(
      db,
    )
  ).rows[0].id;
  const res = await a.call(input);
  assert.equal(res.status, 200);
  assert.match(res.headers.get("cache-control")!, /no-store/);
  const json = (await res.json()) as any;
  assert.equal(json.account.email, a.email);
  assert.equal(json.sentMessages.length, 1);
  assert.equal(json.sentMessages[0].body, "Hello");
  assert.equal(json.clips[0].available, true);
  assert.doesNotMatch(
    JSON.stringify(json),
    /password|digest|sessionId|Other author|fingerprint|accountToken|erasureRef/i,
  );
  const own = await a.call({ action: "media", password: a.password, id: clip });
  assert.equal(await own.text(), "abc");
  assert.equal((await b.call({ action: "media", password: b.password, id: clip })).status, 404);
});
test("deletion requires confirmation, removes the account and preserves replies and the remaining host", async () => {
  const a = await fixture(),
    b = await fixture();
  const data = { action: "delete", password: a.password, confirmation: "DELETE" };
  assert.equal((await a.call({ ...data, confirmation: "no" })).status, 400);
  assert.equal((await a.call({ ...data, password: "wrong" })).status, 403);
  assert.equal((await a.session()).status, 200);
  await sql`INSERT INTO sidewave_profiles(user_id,handle,name) VALUES(${a.id},'leaver','A'),(${b.id},'stayer','B')`.execute(
    db,
  );
  const parent = (
    await sql<{
      id: number;
    }>`INSERT INTO sidewave_comments(author,episode,body,nonce) VALUES(${a.id},'show','post',gen_random_uuid()) RETURNING id`.execute(
      db,
    )
  ).rows[0].id;
  await sql`INSERT INTO sidewave_comments(author,episode,body,parent,nonce) VALUES(${b.id},'show','reply',${parent},gen_random_uuid())`.execute(
    db,
  );
  const room = randomUUID();
  await sql`INSERT INTO sidewave_rooms(id,code,host,queue) VALUES(${room},'sample',${a.id},'["blue-hour"]'::jsonb)`.execute(
    db,
  );
  await sql`INSERT INTO sidewave_participants(listener,room) VALUES(${a.id},${room}),(${b.id},${room})`.execute(
    db,
  );
  await a.issue();
  const res = await a.call(data);
  assert.equal(res.status, 200);
  assert.match(res.headers.get("set-cookie")!, /Max-Age=0/);
  assert.equal((await a.session()).status, 401);
  assert.equal((await b.session()).status, 200);
  assert.equal((await sql`SELECT id FROM users WHERE id=${a.id}`.execute(db)).rows.length, 0);
  assert.equal((await sql`SELECT 1 FROM sidewave_recovery WHERE owner=${a.id}`.execute(db)).rows.length, 0);
  assert.equal(
    (await sql`SELECT id FROM sidewave_comments WHERE author=${b.id} AND parent IS NULL`.execute(db)).rows
      .length,
    1,
  );
  assert.equal((await sql`SELECT id FROM sidewave_rooms WHERE host=${b.id}`.execute(db)).rows.length, 1);
});
test("readiness and latency summaries omit identifying request details", async () => {
  assert.deepEqual(await (await resolveApi(request("health"))).json(), { ready: true });
  const metrics = new ApiMetrics();
  metrics.add(200, 30);
  metrics.add(503, 1700);
  assert.deepEqual(metrics.take(), {
    event: "sidewave.api",
    requests: 2,
    serverErrors: 1,
    clientErrors: 0,
    slow: 1,
    meanMs: 865,
    p95BucketMs: ">1000",
  });
  assert.equal(metrics.take().requests, 0);
});
test("encrypted backups restore into a new directory and honor later deletions", async () => {
  const tmp = await mkdtemp(join(tmpdir(), "sidewave-restore-"));
  try {
    const a = await fixture(),
      b = await fixture(),
      key = randomUUID();
    const file = await backup(database, "data", tmp, key);
    assert.equal(
      (await a.call({ action: "delete", password: a.password, confirmation: "DELETE" })).status,
      200,
    );
    const records = await backup(database, "list", tmp, key);
    const output = join(tmp, "copy");
    const other = await PGlite.create("memory://");
    try {
      await other.exec(
        "CREATE TABLE sidewave_backup_origin AS SELECT gen_random_uuid() AS source_id; CREATE TABLE sidewave_erasures (ref uuid,deleted_at timestamptz)",
      );
      const unrelated = await backup(other, "list", tmp, key);
      await assert.rejects(restore(file, unrelated, output, key), /different databases/);
    } finally {
      await other.close();
    }
    const blob = await readFile(file);
    assert(!blob.includes(b.email));
    blob[70] ^= 1;
    await writeFile(join(tmp, "broken"), blob);
    await assert.rejects(restore(join(tmp, "broken"), records, output, key));
    await restore(file, records, output, key);
    await assert.rejects(restore(file, records, output, key));
    const restored = await PGlite.create(output);
    try {
      assert.equal((await restored.query("SELECT 1 FROM users WHERE id=$1", [a.id])).rows.length, 0);
      assert.equal((await restored.query("SELECT 1 FROM users WHERE id=$1", [b.id])).rows.length, 1);
      assert.equal((await restored.query("SELECT 1 FROM sessions")).rows.length, 0);
    } finally {
      await restored.close();
    }
    assert.equal((await b.session()).status, 200);
  } finally {
    await rm(tmp, { recursive: true, force: true });
  }
});
test("pruning removes only authenticated expired files and ignores unrelated content", async () => {
  const tmp = await mkdtemp(join(tmpdir(), "sidewave-prune-"));
  try {
    const key = randomUUID();
    const list = await backup(database, "list", tmp, key);
    const other = join(tmp, "notes.swb");
    await writeFile(other, "retain");
    assert.equal(await prune(tmp, key), 0);
    const later = Date.now() + 31 * 86400000;
    await assert.rejects(prune(tmp, randomUUID(), later));
    assert.equal(await prune(tmp, key, later), 1);
    await assert.rejects(readFile(list), { code: "ENOENT" });
    assert.equal((await readFile(other)).toString(), "retain");
  } finally {
    await rm(tmp, { recursive: true, force: true });
  }
});
