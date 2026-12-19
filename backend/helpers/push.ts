import { connect } from "node:http2";
import { importPKCS8, SignJWT } from "jose";
import { sql } from "kysely";
import { db } from "./db";

const env = process.env;
export const pushConfigured = () =>
  Boolean(
    env.APNS_KEY_ID &&
      env.APNS_TEAM_ID &&
      env.APNS_PRIVATE_KEY &&
      env.APNS_TOPIC &&
      ["sandbox", "production"].includes(env.APNS_ENV ?? ""),
  );
let cached: { created: number; token: string } | undefined;
async function jwt() {
  const now = Math.floor(Date.now() / 1000);
  if (cached && now - cached.created < 2700) return cached.token;
  const key = await importPKCS8(env.APNS_PRIVATE_KEY!.replace(/\\n/g, "\n"), "ES256");
  const token = await new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: env.APNS_KEY_ID! })
    .setIssuer(env.APNS_TEAM_ID!)
    .setIssuedAt(now)
    .sign(key);
  cached = { token, created: now };
  return token;
}
type Delivery = "sent" | "expired" | "retry" | "reject";
export const payload = JSON.stringify({
  aps: { alert: { title: "Sidewave", body: "You have new activity." }, sound: "default" },
  destination: "activity",
});
async function send(token: string): Promise<Delivery> {
  const authorization = "bearer " + (await jwt());
  return new Promise((resolve) => {
    const client = connect(
      env.APNS_ENV === "production" ? "https://api.push.apple.com" : "https://api.sandbox.push.apple.com",
    );
    const timeout = setTimeout(() => done("retry"), 8000);
    let finished = false;
    function done(result: Delivery) {
      if (finished) return;
      finished = true;
      clearTimeout(timeout);
      client.destroy();
      resolve(result);
    }
    client.on("error", () => done("retry"));
    const req = client.request({
      ":method": "POST",
      ":path": "/3/device/" + token,
      authorization,
      "apns-topic": env.APNS_TOPIC!,
      "apns-push-type": "alert",
      "apns-priority": "10",
      "apns-expiration": "0",
      "apns-collapse-id": "sidewave-activity",
    });
    let status = 0,
      body = "";
    req.on("response", (h) => (status = Number(h[":status"])));
    req.setEncoding("utf8");
    req.on("data", (part) => (body += part));
    req.on("end", () =>
      done(
        status === 200
          ? "sent"
          : status === 410 || body.includes('"BadDeviceToken"')
            ? "expired"
            : status >= 500 || status === 429 || status === 403
              ? "retry"
              : "reject",
      ),
    );
    req.on("error", () => done("retry"));
    req.end(payload);
  });
}
type Job = { alert: number; sessionId: string; token: string; attempts: number };
export async function drain(sendOne: (token: string) => Promise<Delivery> = send) {
  if (sendOne === send && !pushConfigured()) return;
  // Recheck consent at delivery. Deleting a session or alert cascades to its pending jobs.
  await sql`DELETE FROM sidewave_push_outbox o USING sidewave_alerts a,sidewave_profiles p,sessions s
  WHERE o.alert=a.id AND p.user_id=a.recipient AND s.id=o.session_id AND
  (s.user_id<>a.recipient OR s.expires_at<=now() OR NOT p.alerts OR a.category=ANY(p.muted_categories)
   OR a.seen OR a.sent_at<now()-interval '15 minutes' OR o.attempts>=5)`.execute(db);
  for (let i = 0; i < 25; i++) {
    const job = (
      await sql<Job>`WITH due AS (SELECT o.alert,o.session_id FROM sidewave_push_outbox o
    JOIN sessions s ON s.id=o.session_id JOIN sidewave_alerts a ON a.id=o.alert
    JOIN sidewave_profiles p ON p.user_id=a.recipient
    WHERE due_at<=now() AND s.expires_at>now() AND s.user_id=a.recipient AND NOT a.seen AND p.alerts AND NOT(a.category=ANY(p.muted_categories))
    ORDER BY due_at LIMIT 1 FOR UPDATE OF o SKIP LOCKED)
    UPDATE sidewave_push_outbox o SET attempts=o.attempts+1,due_at=now()+interval '30 seconds'*(1+o.attempts)
    FROM due d,sidewave_push b WHERE o.alert=d.alert AND o.session_id=d.session_id AND b.session_id=o.session_id
    RETURNING o.alert,o.session_id,o.attempts,b.token`.execute(db)
    ).rows[0];
    if (!job) return;
    let result: Delivery;
    try {
      result = await sendOne(job.token);
    } catch {
      result = "retry";
    }
    if (result === "expired")
      await sql`DELETE FROM sidewave_push WHERE session_id=${job.sessionId} AND token=${job.token}`.execute(
        db,
      );
    if (result !== "retry" || job.attempts >= 5)
      await sql`DELETE FROM sidewave_push_outbox WHERE alert=${job.alert} AND session_id=${job.sessionId}`.execute(
        db,
      );
  }
}
export function startPush() {
  if (!pushConfigured()) return;
  let running = false;
  setInterval(async () => {
    if (running) return;
    running = true;
    try {
      await drain();
    } catch {
      console.error("sidewave.notification.delivery_failed");
    } finally {
      running = false;
    }
  }, 2000).unref();
}
