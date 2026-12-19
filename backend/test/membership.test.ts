import test, { after, beforeEach } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import superjson from "superjson";
import { sql } from "kysely";
process.env.SIDEWAVE_DATA = "memory://";
process.env.JWT_SECRET = randomUUID() + randomUUID();
const { db } = await import("../helpers/db");
const { resolveApi } = await import("../routes");
const { applyVerified } = await import("../helpers/entitlements");
const { products, bundle, appleEvent } = await import("../helpers/appleStore");
after(() => db.destroy());
beforeEach(() => {
  process.env.SIDEWAVE_STORE = "Demo";
  process.env.NODE_ENV = "test";
});
const path = "account/membership";
function request(cookie: string, route: string, data?: object, extra: Record<string, string> = {}) {
  return resolveApi(
    new Request("http://localhost/_api/" + route, {
      method: data ? "POST" : "GET",
      headers: { cookie, "content-type": "application/json", ...extra },
      body: !data
        ? undefined
        : route.startsWith("auth/")
          ? superjson.stringify(data)
          : JSON.stringify(data),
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
const buy = { action: "purchase", plan: "Individual" };
test("only a signed-in account may read its status or request a stream", async () => {
  assert.equal((await request("", path)).status, 401);
  assert.equal((await request("", "account/plus.wav")).status, 401);
  const a = await listener();
  const first = await a.call();
  assert.equal(first.plan, "Free");
  assert.equal(first.accountToken, (await a.call()).accountToken);
  assert.equal((await a.audio()).status, 403);
  assert.equal((await request(a.cookie, path, buy, { "X-Sidewave-Account": "0" })).status, 403);
  await a.call({ ...buy, owner: 98 }, 400);
});
test("no demo access outside explicit development mode and no invalid signed purchases", async () => {
  const a = await listener();
  assert.equal((await a.call(buy)).access, true);
  process.env.SIDEWAVE_STORE = "Sandbox";
  assert.equal((await a.call()).access, false);
  await a.call(buy, 403);
  await a.call({ action: "verify", transaction: "invalid.apple.purchase" }, 400);
  assert.equal(
    (await request("", "apple/notifications", { signedPayload: "invalid.apple.notification" })).status,
    400,
  );
  assert.equal((await a.call()).history.length, 0);
  process.env.SIDEWAVE_STORE = "Demo";
  process.env.NODE_ENV = "production";
  assert.equal((await a.call()).mode, "Disabled");
  await a.call(buy, 403);
});
test("cancellation keeps the term, renewal extends it, expiry and refunds stop playback", async () => {
  const a = await listener(),
    b = await listener();
  const first = await a.call(buy);
  assert.equal(first.plan, "Individual");
  assert.equal((await b.audio()).status, 403);
  const media = await a.audio("bytes=0-11");
  assert.equal(media.status, 206);
  assert.match(media.headers.get("cache-control")!, /no-store/);
  assert.equal(
    Buffer.from(await media.arrayBuffer())
      .subarray(0, 4)
      .toString(),
    "RIFF",
  );
  assert.equal((await a.audio("bytes=9999999-")).status, 416);
  const end = await a.call({ action: "cancel" });
  assert.equal(end.status, "ending");
  assert.equal(end.until, first.until);
  assert.equal((await a.audio()).status, 200);
  const extended = await a.call({ action: "renew" });
  assert.ok(extended.until > first.until);
  assert.equal((await a.call({ action: "expire" })).access, false);
  assert.equal((await a.audio()).status, 403);
  await a.call(buy);
  assert.equal((await a.call({ action: "refund" })).status, "revoked");
  assert.equal((await a.audio("bytes=0-11")).status, 403);
});
test("Duo is invitation only, private and withdrawn on a block or loss of plan", async () => {
  const a = await listener(true),
    b = await listener(true),
    c = await listener(true);
  const invite = { action: "invite", handle: b.handle };
  await a.call(invite, 403);
  await a.call({ ...buy, plan: "Duo" });
  await a.call(invite);
  await a.call({ ...invite, handle: c.handle }, 409);
  assert.equal((await b.audio()).status, 403);
  await c.call({ action: "accept", handle: a.handle }, 409);
  const joined = await b.call({ action: "accept", handle: a.handle });
  assert.equal(joined.status, "shared");
  assert.deepEqual(joined.history, []);
  assert.equal((await b.audio()).status, 200);
  await b.call({ action: "cancel" }, 409);
  await b.call({ action: "leave", handle: a.handle });
  assert.equal((await b.audio()).status, 403);
  await a.call(invite);
  await b.call({ action: "accept", handle: a.handle });
  await a.call({ action: "block", who: b.id }, 200, "account/social");
  assert.equal((await b.audio()).status, 403);
  await a.call({ action: "unblock", who: b.id }, 200, "account/social");
  assert.equal((await b.call()).pair, null);
  await a.call(invite);
  await b.call({ action: "accept", handle: a.handle });
  await a.call(buy);
  assert.equal((await b.audio()).status, 403);
  assert.equal((await b.call()).pair, null);
});
function decoded(token: string, original: string) {
  return {
    environment: "Sandbox",
    bundleId: bundle,
    transactionId: original,
    originalTransactionId: original,
    appAccountToken: token,
    productId: products.Individual,
    type: "Auto-Renewable Subscription",
    inAppOwnershipType: "PURCHASED",
    purchaseDate: Date.now() - 60000,
    signedDate: Date.now() - 30000,
    expiresDate: Date.now() + 60000,
  };
}
test("validate product, environment, bundle, ownership, ordering and paired renewal identity", () => {
  const d = decoded(randomUUID(), "4801");
  for (const diff of [
    { productId: "other" },
    { environment: "Xcode" },
    { bundleId: "other" },
    { appAccountToken: undefined },
    { inAppOwnershipType: "FAMILY_SHARED" },
    { expiresDate: 5 },
  ]) {
    assert.throws(() => appleEvent("Sandbox", { ...d, ...diff }));
  }
  assert.throws(() => appleEvent("Production", d));
  assert.throws(() =>
    appleEvent("Sandbox", d, {
      kind: "DID_RENEW",
      id: "1",
      occurred: Date.now(),
      renewal: {
        environment: "Sandbox",
        originalTransactionId: "999",
        signedDate: Date.now(),
        autoRenewStatus: 1,
      },
    }),
  );
});
test("verified events bind to one account, deduplicate and reject stale revocation or restoration", async () => {
  process.env.SIDEWAVE_STORE = "Sandbox";
  const a = await listener(),
    b = await listener();
  const d = decoded((await a.call()).accountToken, "1101");
  const e = appleEvent("Sandbox", d);
  await assert.rejects(applyVerified(e, b.id));
  await applyVerified(e, a.id);
  await applyVerified(e, a.id);
  assert.equal((await a.call()).history.length, 1);
  await assert.rejects(applyVerified({ ...e, token: (await b.call()).accountToken }, b.id));
  const renewal = appleEvent("Sandbox", {
    ...d,
    transactionId: "1102",
    purchaseDate: Date.now() - 15000,
    signedDate: Date.now() - 9000,
    expiresDate: d.expiresDate + 60000,
  });
  await applyVerified(renewal);
  await applyVerified({ ...e, eventId: "old-refund", signed: Date.now(), revoked: true });
  assert.equal((await a.call()).access, true);
  await applyVerified({
    ...renewal,
    eventId: "new-refund",
    kind: "REFUND",
    signed: Date.now(),
    revoked: true,
  });
  await applyVerified({ ...renewal, eventId: "replay" });
  assert.equal((await a.call()).access, false);
  assert.equal((await b.call()).access, false);
});
test("signed renewal data controls cancellation and billing grace through its deadline", async () => {
  process.env.SIDEWAVE_STORE = "Sandbox";
  const a = await listener();
  const d = decoded((await a.call()).accountToken, "2101");
  const incoming = {
    originalTransactionId: d.originalTransactionId,
    environment: "Sandbox",
    autoRenewStatus: 0,
    signedDate: Date.now() - 10000,
  };
  await applyVerified(
    appleEvent("Sandbox", d, {
      kind: "DID_CHANGE_RENEWAL_STATUS",
      id: "off",
      occurred: Date.now(),
      renewal: incoming,
    }),
  );
  assert.equal((await a.call()).status, "ending");
  const expired = { ...d, signedDate: Date.now(), expiresDate: Date.now() - 2000 };
  const grace = appleEvent("Sandbox", expired, {
    kind: "DID_FAIL_TO_RENEW",
    id: "retry",
    status: 4,
    occurred: Date.now(),
    renewal: {
      ...incoming,
      signedDate: Date.now(),
      autoRenewStatus: 1,
      gracePeriodExpiresDate: Date.now() + 50000,
    },
  });
  await applyVerified(grace);
  assert.equal((await a.call()).status, "grace");
  await sql`UPDATE sidewave_subscriptions SET grace_until=now()-interval '2 seconds' WHERE owner=${a.id}`.execute(
    db,
  );
  assert.equal((await a.audio()).status, 403);
});

test("a lapsed Duo subscription requires a new invitation even for the same original ID", async () => {
  process.env.SIDEWAVE_STORE = "Sandbox";
  const a = await listener(true),
    b = await listener(true);
  const first = { ...decoded((await a.call()).accountToken, "9001"), productId: products.Duo };
  await applyVerified(appleEvent("Sandbox", first), a.id);
  await a.call({ action: "invite", handle: b.handle });
  await b.call({ action: "accept", handle: a.handle });
  assert.equal((await b.call()).access, true);
  await sql`UPDATE sidewave_subscriptions SET expires_at=now()-interval '8 seconds'
    WHERE owner=${a.id} AND original_id='9001'`.execute(db);
  assert.equal((await b.call()).access, false);
  await applyVerified(
    appleEvent("Sandbox", {
      ...first,
      transactionId: "9002",
      purchaseDate: Date.now() - 2000,
      signedDate: Date.now(),
    }),
    a.id,
  );
  assert.equal((await a.call()).access, true);
  assert.equal((await b.call()).access, false);
  assert.equal((await a.call()).pair, null);
});
