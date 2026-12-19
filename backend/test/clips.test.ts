import test, { after } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { sql } from "kysely";
import superjson from "superjson";

process.env.SIDEWAVE_DATA = "memory://";
process.env.JWT_SECRET = randomUUID() + randomUUID();
const { resolveApi } = await import("../routes");
const { db } = await import("../helpers/db");
after(() => db.destroy());
const audio = readFileSync(new URL("../../assets/previews/blue-hour.mp3", import.meta.url));
const path = "account/clips";
async function request(cookie: string, route: string, body?: object, range?: string) {
  const binary = body instanceof Uint8Array;
  return resolveApi(
    new Request("http://localhost/_api/" + route, {
      method: body ? "POST" : "GET",
      headers: {
        cookie,
        "content-type": binary ? "application/octet-stream" : "application/json",
        ...(range ? { range } : {}),
      },
      body: !body
        ? undefined
        : binary
          ? new Uint8Array(body)
          : route.startsWith("auth/")
            ? superjson.stringify(body)
            : JSON.stringify(body),
    }),
  );
}
async function json(r: Promise<Response>, status = 200) {
  const res = await r;
  const result = (await res.json()) as any;
  assert.equal(res.status, status, JSON.stringify(result).slice(0, 180));
  return result;
}
async function member(profile = true) {
  const name = "m" + randomUUID().slice(0, 8);
  const r = await request("", "auth/register_with_password", {
    email: name + "@example.test",
    displayName: name,
    password: randomUUID(),
  });
  assert.equal(r.status, 200);
  const { user } = superjson.parse<{ user: { id: number } }>(await r.text());
  const cookie = r.headers.get("set-cookie")!.split(";")[0];
  const social = (action: string, details: object) =>
    json(request(cookie, "account/social", { action, ...details }));
  if (profile)
    await social("profile", {
      name,
      handle: name,
      bio: "",
      revision: 0,
      private: true,
      listed: false,
      messages: "mutual",
      alerts: true,
    });
  return {
    id: user.id,
    social,
    upload: (data: Uint8Array = audio, nonce = randomUUID(), code = 200) =>
      json(request(cookie, path + "/upload?nonce=" + nonce, data), code),
    post: (data: object, code = 200) => json(request(cookie, path, data), code),
    get: (view: string, code = 200) => json(request(cookie, path + "?view=" + view), code),
    media: (id: number, revision = 1, range?: string, extra = "") =>
      request(cookie, path + "?view=play&id=" + id + "&revision=" + revision + extra, undefined, range),
  };
}
const publish = (id: number, audience = "private") => ({
  action: "publish",
  id,
  revision: 1,
  audience,
  title: "First take",
  sticker: "New music",
  art: 4,
  caption: "Late night",
  startMs: 500,
  endMs: 2000,
});

test("signed uploads validate media, limit size and deduplicate retries", async () => {
  const a = await member(false);
  assert.equal((await request("", path + "/upload?nonce=" + randomUUID(), audio)).status, 401);
  await a.upload(Buffer.from("not media"), randomUUID(), 422);
  await a.upload(new Uint8Array(24 * 1024 * 1024 + 1), randomUUID(), 413);
  const long = execFileSync("ffmpeg", [
    "-v",
    "error",
    "-f",
    "lavfi",
    "-i",
    "anullsrc=r=8000:cl=mono",
    "-t",
    "93",
    "-f",
    "mp3",
    "pipe:1",
  ]);
  await a.upload(long, randomUUID(), 422);
  const nonce = randomUUID(),
    draft = await a.upload(audio, nonce);
  assert.deepEqual(await a.upload(audio, nonce), draft);
  await a.upload(Buffer.from("other"), nonce, 409);
  const library = await a.get("mine");
  assert.equal(library.rows.length, 1);
  assert.equal(library.rows[0].state, "draft");
  assert.equal(library.rows[0].media, undefined);
  await a.post(publish(draft.id, "community"), 403);
  await a.post(publish(draft.id));
  await a.upload(audio, nonce, 409);
});
test("draft isolation, range playback and irreversible trim", async () => {
  const a = await member(),
    b = await member();
  const { id } = await a.upload();
  await b.get("detail&id=" + id, 404);
  assert.equal((await b.media(id)).status, 404);
  await b.post(publish(id), 404);
  const draft = await a.media(id);
  assert.equal(draft.status, 200);
  assert.equal(draft.headers.get("content-type"), "audio/mpeg");
  assert.match(draft.headers.get("cache-control")!, /no-store/);
  const whole = new Uint8Array(await draft.arrayBuffer());
  const part = await a.media(id, 1, "bytes=12-45");
  assert.equal(part.status, 206);
  assert.deepEqual(new Uint8Array(await part.arrayBuffer()), whole.slice(12, 46));
  assert.equal((await a.media(id, 1, "bytes=99000000-")).status, 416);
  await a.post({ ...publish(id), endMs: 999999 }, 400);
  await a.post({ ...publish(id), endMs: 100 }, 400);
  await a.post(publish(id, "community"));
  await a.post(publish(id), 409);
  const clip = (await b.get("detail&id=" + id)).clip;
  assert.equal(clip.title, "First take");
  assert.ok(Math.abs(clip.durationMs - 1500) < 100);
  assert.equal((await a.media(id, 1)).status, 404);
  assert.ok((await (await b.media(id, 2)).arrayBuffer()).byteLength < whole.length);
});
test("follower consent, revocation, audience changes and blocks affect playback and feed", async () => {
  const a = await member(),
    b = await member(),
    c = await member(false);
  const { id } = await a.upload();
  await a.post(publish(id, "followers"));
  await b.social("follow", { who: a.id });
  assert.equal((await b.media(id, 2)).status, 404);
  await a.social("approve", { who: b.id });
  assert.equal((await b.media(id, 2)).status, 200);
  assert.ok((await b.get("feed")).rows.some((v: any) => v.id === id));
  await a.social("remove", { who: b.id });
  assert.equal((await b.media(id, 2, "bytes=3-15")).status, 404);
  const policy = { action: "audience", id, revision: 2, audience: "community" };
  await b.post(policy, 404);
  await a.post(policy);
  await a.post(policy, 409);
  assert.equal((await c.media(id, 3)).status, 404);
  assert.equal((await b.media(id, 3)).status, 200);
  await a.social("block", { who: b.id });
  assert.equal((await b.media(id, 3)).status, 404);
  assert.ok(!(await b.get("feed")).rows.some((v: any) => v.id === id));
  await a.social("unblock", { who: b.id });
  await a.post({ ...policy, revision: 3, audience: "private" });
  assert.equal((await b.media(id, 4)).status, 404);
  await b.post({ action: "delete", id, revision: 4 }, 404);
  await a.post({ action: "delete", id, revision: 4 });
  assert.equal((await a.media(id, 4)).status, 404);
  assert.equal((await a.get("mine")).rows.length, 0);
  assert.equal(
    (await sql<{ media: Uint8Array | null }>`SELECT media FROM sidewave_clips WHERE id=${id}`.execute(db))
      .rows[0].media,
    null,
  );
});
test("video transcodes to MP4, supports a cut, then deletes", async () => {
  const a = await member();
  const movie = execFileSync("ffmpeg", [
    "-v",
    "error",
    "-f",
    "lavfi",
    "-i",
    "testsrc2=size=160x120:rate=15",
    "-t",
    "2.5",
    "-c:v",
    "libvpx",
    "-f",
    "webm",
    "pipe:1",
  ]);
  const { id } = await a.upload(movie);
  assert.equal((await a.media(id)).headers.get("content-type"), "video/mp4");
  await a.post(publish(id));
  const clip = (await a.get("detail&id=" + id)).clip;
  assert.equal(clip.kind, "video");
  assert.ok(Math.abs(clip.durationMs - 1500) < 100);
  await a.post({ action: "delete", id, revision: 2 });
  await a.get("detail&id=" + id, 404);
});
test("only active report reviewers can access reported private media or remove a clip", async () => {
  const a = await member(),
    b = await member(),
    admin = await member();
  await db.updateTable("users").set({ role: "admin" }).where("id", "=", admin.id).execute();
  const { id } = await a.upload();
  await a.post(publish(id, "community"));
  const report = { action: "report", id, revision: 2, reason: "Spam" };
  await a.post(report, 403);
  await b.post(report);
  await b.post(report);
  await b.get("reports", 403);
  const queue = (await admin.get("reports")).rows;
  assert.equal(queue.length, 1);
  await a.post({ action: "audience", id, revision: 2, audience: "private" });
  const ref = queue[0].report;
  assert.equal((await admin.media(id, 3)).status, 404);
  assert.equal((await admin.media(id, 3, undefined, "&report=" + ref)).status, 200);
  assert.equal((await b.media(id, 3, undefined, "&report=" + ref)).status, 404);
  const decision = { action: "moderate", id, revision: 3, report: ref, decision: "remove" };
  await b.post(decision, 403);
  await admin.post({ ...decision, decision: "dismiss" });
  assert.equal((await admin.media(id, 3, undefined, "&report=" + ref)).status, 404);
  await a.post({ action: "audience", id, revision: 3, audience: "community" });
  await b.post({ ...report, revision: 4 });
  await admin.post({ ...decision, revision: 4, report: (await admin.get("reports")).rows[0].report });
  assert.equal((await a.media(id, 4)).status, 404);
  assert.equal((await admin.get("reports")).rows.length, 0);
});
test("resuming selected edits keeps the entire draft private until publish", async () => {
  const a = await member(),
    b = await member();
  const { id } = await a.upload();
  const draft = await a.media(id);
  const data = await draft.arrayBuffer();
  const edit = { ...publish(id, "community"), action: "save" };
  await b.post(edit, 404);
  await a.post({ ...edit, startMs: 3200 }, 400);
  await a.post(edit);
  await a.post(edit, 409);
  const item = (await a.get("detail&id=" + id)).clip;
  assert.equal(item.state, "draft");
  assert.equal(item.audience, "private");
  assert.equal(item.plannedAudience, "community");
  assert.equal(item.draftStart, 500);
  assert.equal(item.draftEnd, 2000);
  assert.equal(item.title, edit.title);
  assert.deepEqual(await (await a.media(id, 2)).arrayBuffer(), data);
  assert.equal((await b.media(id, 2)).status, 404);
  await a.post({ ...edit, action: "publish", revision: 2 });
  const result = (await b.get("detail&id=" + id)).clip;
  assert.equal(result.draftEnd, null);
  assert.equal(result.plannedAudience, null);
  assert.ok(result.durationMs < 1700);
  await a.post({ ...edit, revision: 3 }, 409);
});
