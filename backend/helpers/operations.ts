import { sql } from "kysely";
import { db } from "./db";

const headers = { "Cache-Control": "no-store" };
export async function health() {
  try {
    await sql`SELECT 1 FROM sidewave_erasures LIMIT 1`.execute(db);
    return Response.json({ ready: true }, { headers });
  } catch {
    return Response.json({ ready: false }, { status: 503, headers });
  }
}
export function maintain() {
  return db.transaction().execute(async (tx) => {
    await sql`DELETE FROM sidewave_recovery WHERE expires<=now() OR failures>=5`.execute(tx);
    await sql`DELETE FROM sidewave_recovery_requests WHERE requested_at<now()-interval '1 hour'`.execute(
      tx,
    );
    await sql`DELETE FROM sidewave_privacy_attempts WHERE attempted_at<now()-interval '15 minutes'`.execute(
      tx,
    );
    await sql`DELETE FROM sessions WHERE expires_at<=now()`.execute(tx);
    await sql`DELETE FROM login_attempts WHERE attempted_at<now()-interval '24 hours'`.execute(tx);
    await sql`DELETE FROM sidewave_playlist_invites WHERE expires_at<=now()`.execute(tx);
    await sql`DELETE FROM sidewave_downloads WHERE expires<=now()`.execute(tx);
    await sql`DELETE FROM sidewave_rooms WHERE touched<now()-interval '90 seconds'`.execute(tx);
    await sql`DELETE FROM sidewave_erasures WHERE deleted_at<now()-interval '35 days'`.execute(tx);
  });
}
export class ApiMetrics {
  private requests = 0;
  private failures = 0;
  private clientErrors = 0;
  private slow = 0;
  private samples = [0, 0, 0, 0, 0, 0];
  private total = 0;
  add(status: number, ms: number) {
    this.requests++;
    this.total += ms;
    if (status >= 500) this.failures++;
    else if (status >= 400) this.clientErrors++;
    if (ms >= 1000) this.slow++;
    this.samples[[50, 100, 250, 500, 1000, Infinity].findIndex((max) => ms <= max)]++;
  }
  take() {
    let i = 0,
      n = 0;
    while (i < 5 && (n += this.samples[i]) < this.requests * 0.95) i++;
    const stats = {
      event: "sidewave.api",
      requests: this.requests,
      serverErrors: this.failures,
      clientErrors: this.clientErrors,
      slow: this.slow,
      meanMs: this.requests ? Math.round(this.total / this.requests) : 0,
      p95BucketMs: this.requests ? [50, 100, 250, 500, 1000, ">1000"][i] : null,
    };
    this.requests = this.failures = this.clientErrors = this.slow = this.total = 0;
    this.samples.fill(0);
    return stats;
  }
}
