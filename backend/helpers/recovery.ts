import { createHash, randomBytes, timingSafeEqual } from "node:crypto";
import { sql } from "kysely";
import { z } from "zod";
import { db } from "./db";
import { generatePasswordHash } from "./generatePasswordHash";
import { clearServerSession } from "./getSetServerSession";
import { SharedFailure } from "./sharedSession";

const email = z.string().trim().max(254).email().toLowerCase();
const recovery = z.discriminatedUnion("action", [
  z.object({ action: z.literal("request"), email }).strict(),
  z
    .object({
      action: z.literal("reset"),
      email,
      code: z
        .string()
        .trim()
        .toUpperCase()
        .regex(/^[0-9A-F]{12}$/),
      password: z
        .string()
        .min(8)
        .refine((p) => Buffer.byteLength(p) <= 72),
    })
    .strict(),
]);
type SendCode = (email: string, code: string) => Promise<void>;
const info = "If this address has an account, we’ll send a code. Check your inbox and spam folder.";
const invalid = "This code is invalid or has expired. Check it or request another.";
const hash = (text: string) => createHash("sha256").update(text).digest("hex");
export const addressKey = (email: string) => hash(email.trim().toLowerCase());
const options = { headers: { "Cache-Control": "no-store" } };
const sendEmail: SendCode = async (to, code) => {
  const response = await fetch("https://api.resend.com/emails", {
    method: "POST",
    redirect: "error",
    signal: AbortSignal.timeout(8000),
    headers: { "Content-Type": "application/json", Authorization: "Bearer " + process.env.RESEND_API_KEY },
    body: JSON.stringify({
      from: process.env.SIDEWAVE_MAIL_FROM,
      to: [to],
      subject: "Reset your Sidewave password",
      text:
        "Enter " +
        code +
        " in Sidewave to reset your password. The code expires in 15 minutes. If you did not request this, ignore this email. Never share this code.",
    }),
  });
  if (!response.ok) throw new Error("Delivery unavailable");
};

async function issue(address: string, send: SendCode) {
  const key = addressKey(address);
  const result = await db.transaction().execute(async (tx) => {
    await sql`SELECT pg_advisory_xact_lock(hashtextextended(${address},0))`.execute(tx);
    const recent = (
      await sql<{ requestedAt: Date }>`SELECT requested_at FROM sidewave_recovery_requests
      WHERE address_digest=${key} AND requested_at>now()-interval '1 hour'`.execute(tx)
    ).rows;
    if (recent.length >= 4 || recent.some((r) => Date.now() - Number(r.requestedAt) < 60000)) return;
    await sql`INSERT INTO sidewave_recovery_requests(address_digest) VALUES(${key})`.execute(tx);
    const account = (
      await sql<{ id: number }>`SELECT id FROM users WHERE lower(email)=${address} FOR UPDATE`.execute(tx)
    ).rows[0];
    if (!account) return;
    const code = randomBytes(6).toString("hex").toUpperCase(),
      digest = hash(key + code);
    await sql`INSERT INTO sidewave_recovery(owner,digest) VALUES(${account.id},${digest})
    ON CONFLICT(owner) DO UPDATE SET digest=excluded.digest,expires=excluded.expires,failures=0`.execute(
      tx,
    );
    return { id: account.id, code, digest };
  });
  if (result) {
    // Respond independently of provider latency. A failed delivery invalidates only that request.
    void send(address, result.code)
      .catch(async () => {
        console.error("sidewave.recovery.delivery_failed");
        await sql`DELETE FROM sidewave_recovery WHERE owner=${result.id} AND digest=${result.digest}`.execute(
          db,
        );
      })
      .catch(() => console.error("sidewave.recovery.cleanup_failed"));
  }
}

async function reset(address: string, code: string, password: string) {
  return db.transaction().execute(async (tx) => {
    await sql`SELECT pg_advisory_xact_lock(hashtextextended(${address},0))`.execute(tx);
    const row = (
      await sql<{
        owner: number;
        digest: string;
      }>`SELECT owner,digest FROM sidewave_recovery r JOIN users u ON u.id=r.owner
    WHERE lower(u.email)=${address} AND expires>now() AND failures<5 FOR UPDATE`.execute(tx)
    ).rows[0];
    if (!row) return false;
    if (
      !timingSafeEqual(Buffer.from(row.digest, "hex"), Buffer.from(hash(addressKey(address) + code), "hex"))
    ) {
      await sql`UPDATE sidewave_recovery SET failures=failures+1 WHERE owner=${row.owner}`.execute(tx);
      return false;
    }
    const passwordHash = await generatePasswordHash(password);
    const updated =
      await sql`UPDATE user_passwords SET password_hash=${passwordHash} WHERE user_id=${row.owner} RETURNING user_id`.execute(
        tx,
      );
    if (!updated.rows.length) return false;
    await sql`DELETE FROM sidewave_recovery WHERE owner=${row.owner}`.execute(tx);
    await sql`DELETE FROM sessions WHERE user_id=${row.owner}`.execute(tx);
    await sql`DELETE FROM login_attempts WHERE lower(email)=${address}`.execute(tx);
    return true;
  });
}

export function recoveryHandler(deliver?: SendCode) {
  return async (req: Request) => {
    try {
      const input = recovery.safeParse(await req.json().catch(() => null));
      if (!input.success)
        throw new SharedFailure(
          400,
          "Enter a valid email, a 12-character code and a password of 8 to 72 bytes.",
        );
      const v = input.data;
      if (v.action === "request") {
        if (!deliver && (!process.env.RESEND_API_KEY || !process.env.SIDEWAVE_MAIL_FROM))
          throw new SharedFailure(503, "Password reset email is unavailable on this server.");
        await issue(v.email, deliver ?? sendEmail);
        return Response.json({ message: info }, options);
      }
      if (!(await reset(v.email, v.code, v.password))) throw new SharedFailure(400, invalid);
      const response = Response.json({ reset: true }, options);
      clearServerSession(response);
      return response;
    } catch (e) {
      const known = e instanceof SharedFailure;
      return Response.json(
        { error: known ? e.message : "Recovery is temporarily unavailable." },
        { ...options, status: known ? e.status : 500 },
      );
    }
  };
}
