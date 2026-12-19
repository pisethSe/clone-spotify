import { randomUUID } from "node:crypto";
import { sql } from "kysely";
import { db } from "./db";
import { SharedFailure as Failure } from "./sharedSession";
import { type Tx, visible } from "./socialStore";
import { products, planFor, type Channel, type StoreEvent, type Plan } from "./appleStore";

type Term = {
  owner: number;
  original: string;
  transaction: string;
  product: string;
  purchased: Date;
  expires: Date;
  signed: Date;
  revoked: boolean;
  renews: boolean | null;
  grace: Date | null;
  renewalAt: Date | null;
};
const fields = sql`owner, original_id AS original, transaction_id AS transaction, product, purchased_at AS purchased,
 expires_at AS expires, signed_at AS signed, revoked,auto_renew AS renews,grace_until AS grace, renewal_at AS "renewalAt"`;
const until = (v: Term) => Math.max(+v.expires, v.grace ? +v.grace : 0);
function active(v: Term | undefined): v is Term {
  return !!v && !v.revoked && until(v) > Date.now();
}
export async function tokenFor(tx: Tx, user: number) {
  await sql`INSERT INTO sidewave_store_accounts(user_id,account_token) VALUES(${user},${randomUUID()})
   ON CONFLICT(user_id) DO NOTHING`.execute(tx);
  return (
    await sql<{
      token: string;
    }>`SELECT account_token AS token FROM sidewave_store_accounts WHERE user_id=${user}`.execute(tx)
  ).rows[0].token;
}

async function latest(tx: Tx, user: number, mode: Channel) {
  return (
    await sql<Term>`SELECT ${fields} FROM sidewave_subscriptions WHERE environment=${mode} AND owner=${user}
  ORDER BY (NOT revoked AND greatest(expires_at,grace_until)>now()) DESC,purchased_at DESC,signed_at DESC LIMIT 1`.execute(
      tx,
    )
  ).rows[0] as Term | undefined;
}
const conflict = () => new Failure(409, "This purchase belongs to a different Sidewave account.");
export async function recordEvent(tx: Tx, e: StoreEvent, user?: number) {
  const account = (
    await sql<{ owner: number }>`SELECT user_id AS owner FROM sidewave_store_accounts
  WHERE account_token=${e.token} FOR UPDATE`.execute(tx)
  ).rows[0];
  if (!account || (user !== undefined && account.owner !== user)) throw conflict();
  const owner = account.owner;
  planFor(e.product);
  await sql`INSERT INTO sidewave_subscriptions(environment,original_id,owner,transaction_id,product,purchased_at,expires_at,signed_at,revoked)
  VALUES(${e.mode},${e.original},${owner},${e.transaction},${e.product},${new Date(e.purchased)},${new Date(e.expires)},${new Date(e.signed)},${e.revoked})
  ON CONFLICT(environment,original_id) DO NOTHING RETURNING owner`.execute(tx);
  const old = (
    await sql<Term>`SELECT ${fields} FROM sidewave_subscriptions
   WHERE environment=${e.mode} AND original_id=${e.original} FOR UPDATE`.execute(tx)
  ).rows[0];
  if (old.owner !== owner) throw conflict();
  const added =
    await sql`INSERT INTO sidewave_store_events(environment,event_id,original_id,transaction_id,product,kind,occurred_at)
   VALUES(${e.mode},${e.eventId},${e.original},${e.transaction},${e.product},${e.kind},${new Date(e.occurred)})
   ON CONFLICT DO NOTHING RETURNING event_id`.execute(tx);
  if (!added.rows.length) return;
  const same = old.transaction === e.transaction;
  // A late refund of an earlier billing period cannot revoke a later renewal.
  const newer =
    !same && (e.purchased > +old.purchased || (e.purchased === +old.purchased && e.signed > +old.signed));
  if (!newer && !same) return;
  // A new paid period after a lapse must not silently re-enroll a former guest.
  if (newer && e.purchased > until(old)) {
    await sql`DELETE FROM sidewave_duo WHERE environment=${e.mode} AND owner=${owner}
      AND original_id=${e.original}`.execute(tx);
  }
  if (newer || (same && e.signed >= +old.signed)) {
    const revoked = e.revoked || (same && old.revoked && e.kind !== "REFUND_REVERSED");
    await sql`UPDATE sidewave_subscriptions SET transaction_id=${e.transaction},product=${e.product},
   purchased_at=${new Date(e.purchased)},expires_at=${new Date(e.expires)},signed_at=${new Date(e.signed)},
   revoked=${revoked},grace_until=CASE WHEN ${newer || revoked} THEN NULL ELSE grace_until END,
   auto_renew=CASE WHEN ${newer} THEN NULL ELSE auto_renew END,
   renewal_at=CASE WHEN ${newer} THEN NULL ELSE renewal_at END
   WHERE environment=${e.mode} AND original_id=${e.original}`.execute(tx);
  }
  if (e.renewal) {
    const r = e.renewal;
    await sql`UPDATE sidewave_subscriptions SET auto_renew=${r.auto},renewal_at=${new Date(r.signed)},
    grace_until=${r.grace ? new Date(r.grace) : null} WHERE environment=${e.mode} AND original_id=${e.original}
    AND (renewal_at IS NULL OR renewal_at<${new Date(r.signed)})`.execute(tx);
  }
  const current = await latest(tx, owner, e.mode);
  if (!active(current) || current.product !== products.Duo) {
    await sql`DELETE FROM sidewave_duo WHERE environment=${e.mode} AND owner=${owner}`.execute(tx);
  } else {
    await sql`DELETE FROM sidewave_duo WHERE environment=${e.mode} AND owner=${owner}
   AND original_id<>${current.original}`.execute(tx);
  }
  if (active(current))
    await sql`DELETE FROM sidewave_duo WHERE environment=${e.mode} AND listener=${owner}`.execute(tx);
}
export async function applyVerified(e: StoreEvent, user?: number) {
  return db.transaction().execute((tx) => recordEvent(tx, e, user));
}

type Pair = {
  owner: number;
  listener: number;
  accepted: boolean;
  handle: string;
  until: Date;
  original: string;
};
async function pairFor(tx: Tx, user: number, mode: Channel) {
  return (
    await sql<Pair>`SELECT d.owner,d.listener,d.accepted,p.handle,d.original_id AS original,
  greatest(s.expires_at,s.grace_until) AS until
 FROM sidewave_duo d JOIN sidewave_subscriptions s ON s.original_id=d.original_id AND s.environment=d.environment AND s.owner=d.owner
 JOIN sidewave_profiles p ON p.user_id=CASE WHEN d.owner=${user} THEN d.listener ELSE d.owner END
 WHERE (d.owner=${user} OR d.listener=${user}) AND d.environment=${mode} AND s.product=${products.Duo}
 AND NOT s.revoked AND greatest(s.expires_at,s.grace_until)>now() AND ${visible(user, sql.ref("p.user_id"))}`.execute(
      tx,
    )
  ).rows[0] as Pair | undefined;
}
export async function entitlement(tx: Tx, user: number, mode: Channel) {
  const own = await latest(tx, user, mode);
  const pair = await pairFor(tx, user, mode);
  const shared = pair?.listener === user && pair.accepted;
  const inactive = own?.revoked ? "revoked" : own ? "expired" : "free";
  const paid = active(own);
  const plan = paid ? planFor(own.product) : shared ? "Duo" : "Free";
  const status = paid
    ? +own.expires <= Date.now()
      ? "grace"
      : own.renews === false
        ? "ending"
        : "active"
    : shared
      ? "shared"
      : inactive;
  return {
    plan,
    status,
    access: paid || !!shared,
    until: shared ? pair!.until : own ? new Date(until(own)) : null,
    renews: paid ? own.renews : null,
    pair: pair ? { host: pair.owner === user, handle: pair.handle, accepted: pair.accepted } : null,
  };
}
export async function snapshot(tx: Tx, user: number, mode: Channel) {
  const accountToken = await tokenFor(tx, user);
  const member = await entitlement(tx, user, mode);
  const history = (
    await sql`SELECT DISTINCT e.kind,e.occurred_at AS "at",e.product
   FROM sidewave_store_events e JOIN sidewave_subscriptions s USING(environment,original_id)
   WHERE s.owner=${user} AND s.environment=${mode} ORDER BY "at" DESC LIMIT 12`.execute(tx)
  ).rows;
  return { ...member, accountToken, mode, history, products };
}

export async function share(tx: Tx, user: number, mode: Channel, action: string, handle?: string) {
  const invalid = () => new Failure(409, "This Duo invitation is unavailable. Refresh and try again.");
  const member = await entitlement(tx, user, mode);
  if (action === "invite") {
    const term = await latest(tx, user, mode);
    if (!active(term) || term.product !== products.Duo)
      throw new Failure(403, "A Duo subscription is required.");
    const other = (
      await sql<{ id: number }>`SELECT p.user_id AS id FROM sidewave_profiles p
   WHERE p.handle=${handle} AND p.user_id<>${user} AND ${visible(user, sql.ref("p.user_id"))}
   AND EXISTS(SELECT 1 FROM sidewave_profiles WHERE user_id=${user})`.execute(tx)
    ).rows[0];
    if (!other) throw new Failure(404, "Both listeners need community profiles. Check the exact handle.");
    if (member.pair || (await entitlement(tx, other.id, mode)).access) throw invalid();
    await sql`DELETE FROM sidewave_duo d WHERE d.environment=${mode} AND (d.owner=${user} OR d.listener=${other.id})
    AND NOT EXISTS (SELECT 1 FROM sidewave_subscriptions s WHERE s.original_id=d.original_id AND s.environment=d.environment
     AND s.product=${products.Duo} AND NOT s.revoked AND greatest(s.expires_at,s.grace_until)>now())`.execute(
      tx,
    );
    const r = await sql`INSERT INTO sidewave_duo(environment,owner,listener,original_id)
    VALUES(${mode},${user},${other.id},${term.original}) ON CONFLICT DO NOTHING RETURNING owner`.execute(
      tx,
    );
    if (!r.rows.length) throw invalid();
  } else {
    if (!member.pair || member.pair.handle !== handle) throw invalid();
    if (action === "accept") {
      if (member.pair.host || member.pair.accepted || member.access) throw invalid();
      const changed =
        await sql`UPDATE sidewave_duo SET accepted=true WHERE environment=${mode} AND listener=${user}
     AND NOT accepted AND owner=(SELECT user_id FROM sidewave_profiles WHERE handle=${handle}) RETURNING owner`.execute(
          tx,
        );
      if (!changed.rows.length) throw invalid();
    } else {
      await sql`DELETE FROM sidewave_duo WHERE environment=${mode} AND (owner=${user} OR listener=${user})`.execute(
        tx,
      );
    }
  }
}
export async function simulate(tx: Tx, user: number, action: string, plan?: Plan) {
  if (process.env.SIDEWAVE_STORE !== "Demo" || process.env.NODE_ENV === "production")
    throw new Failure(403, "Demo billing is off.");
  const token = await tokenFor(tx, user);
  const old = await latest(tx, user, "Demo");
  const now = Math.max(Date.now(), old ? +old.signed + 1 : 0);
  const start = action === "purchase" || action === "renew";
  if (!active(old) && action !== "purchase") throw new Failure(409, "No active demo purchase.");
  const transaction = start ? randomUUID() : old!.transaction;
  const original = old?.original ?? randomUUID();
  const expires =
    action === "expire"
      ? now - 1
      : start
        ? (action === "renew" ? +old!.expires : now) + 30 * 86400000
        : +old!.expires;
  await recordEvent(
    tx,
    {
      mode: "Demo",
      transaction,
      original,
      token,
      eventId: randomUUID(),
      product: plan ? products[plan] : old!.product,
      purchased: start ? now : +old!.purchased,
      signed: now,
      occurred: now,
      expires,
      kind: action.toUpperCase(),
      revoked: action === "refund",
      renewal: { auto: !["cancel", "refund", "expire"].includes(action), signed: now, grace: null },
    },
    user,
  );
}
