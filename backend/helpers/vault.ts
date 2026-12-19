import { pg_trgm } from "@electric-sql/pglite/contrib/pg_trgm";
import { PGlite } from "@electric-sql/pglite";
import { scryptSync, randomBytes, createCipheriv, createDecipheriv } from "node:crypto";
import { mkdir, writeFile, readFile, readdir, unlink, rm } from "node:fs/promises";
import { join } from "node:path";
import { z } from "zod";

const maxAge = 30 * 86400000;
const ledger = z.array(z.object({ ref: z.string().uuid(), deleted_at: z.string().datetime() }));
type Kind = "data" | "list";
function seal(payload: Buffer, kind: Kind, secret: string) {
  if (secret.length < 32)
    throw Error("Set SIDEWAVE_BACKUP_KEY to a strong passphrase of 32 or more characters.");
  const salt = randomBytes(16),
    iv = randomBytes(12);
  const header = Buffer.concat([
    Buffer.from("SW08" + kind),
    Buffer.from(Date.now().toString().padStart(13, "0")),
    salt,
    iv,
  ]);
  const cipher = createCipheriv("aes-256-gcm", scryptSync(secret, salt, 32), iv);
  cipher.setAAD(header);
  return Buffer.concat([header, cipher.update(payload), cipher.final(), cipher.getAuthTag()]);
}
function open(blob: Buffer, kind: Kind, secret: string) {
  if (blob.length < 65 || blob.subarray(0, 8).toString() !== "SW08" + kind)
    throw Error("Invalid backup format.");
  const decipher = createDecipheriv(
    "aes-256-gcm",
    scryptSync(secret, blob.subarray(21, 37), 32),
    blob.subarray(37, 49),
  );
  decipher.setAAD(blob.subarray(0, 49));
  decipher.setAuthTag(blob.subarray(-16));
  const payload = Buffer.concat([decipher.update(blob.subarray(49, -16)), decipher.final()]);
  return { payload, at: Number(blob.subarray(8, 21).toString()) };
}
async function snapshot(client: PGlite, kind: Kind) {
  await client.query("SELECT 1 FROM sidewave_erasures LIMIT 1");
  if (kind === "list")
    return Buffer.from(
      JSON.stringify((await client.query("SELECT ref,deleted_at FROM sidewave_erasures")).rows),
    );
  const dump = await client.dumpDataDir("gzip");
  return Buffer.from(await dump.arrayBuffer());
}
export async function backup(client: PGlite, kind: Kind, output: string, secret: string) {
  const { rows } = await client.query<{ source_id: string }>("SELECT source_id FROM sidewave_backup_origin");
  const source = z.string().uuid().parse(rows[0]?.source_id);
  const payload = seal(Buffer.concat([Buffer.from(source), await snapshot(client, kind)]), kind, secret);
  await mkdir(output, { recursive: true, mode: 0o700 });
  const name = join(
    output,
    "sidewave-" + kind + "-" + Date.now() + "-" + randomBytes(4).toString("hex") + ".swb",
  );
  await writeFile(name, payload, { mode: 0o600, flag: "wx" });
  return name;
}
export async function restore(source: string, records: string, destination: string, secret: string) {
  const data = open(await readFile(source), "data", secret),
    list = open(await readFile(records), "list", secret);
  if (
    !Number.isFinite(data.at) ||
    !Number.isFinite(list.at) ||
    list.at > Date.now() ||
    Date.now() - data.at > maxAge ||
    list.at < data.at ||
    Date.now() - list.at > 86400000
  )
    throw Error("Use a backup from the last 30 days and a new erasure list from after the backup.");
  if (!data.payload.subarray(0, 36).equals(list.payload.subarray(0, 36)))
    throw Error("Backup and erasure list belong to different databases.");
  const deleted = ledger.parse(JSON.parse(list.payload.subarray(36).toString()));
  // Exclusive creation prevents replacement of a working database.
  await mkdir(destination, { mode: 0o700 });
  try {
    const client = await PGlite.create(destination, {
      extensions: { pg_trgm },
      loadDataDir: new Blob([new Uint8Array(data.payload.subarray(36))]),
    });
    try {
      await client.transaction(async (tx) => {
        await tx.exec(
          "DELETE FROM sessions;DELETE FROM login_attempts;DELETE FROM sidewave_recovery;DELETE FROM sidewave_privacy_attempts;DELETE FROM sidewave_recovery_requests;DELETE FROM sidewave_rooms;DELETE FROM sidewave_playlist_invites;",
        );
        for (const row of deleted) {
          await tx.query("DELETE FROM users WHERE erasure_ref=$1", [row.ref]);
          await tx.query(
            "INSERT INTO sidewave_erasures(ref,deleted_at) VALUES($1,$2) ON CONFLICT DO NOTHING",
            [row.ref, row.deleted_at],
          );
        }
      });
      const check = await client.query("SELECT count(*)::int AS listeners FROM users");
      return check.rows[0];
    } finally {
      await client.close();
    }
  } catch (error) {
    // Only this call created destination. Never leave a partial restore available to the app.
    await rm(destination, { recursive: true, force: true });
    throw error;
  }
}
export async function prune(folder: string, secret: string, now = Date.now()) {
  let removed = 0;
  for (const entry of await readdir(folder, { withFileTypes: true })) {
    const match = /^sidewave-(list|data)-\d{13}-[a-f0-9]{8}\.swb$/.exec(entry.name);
    if (!entry.isFile() || !match) continue;
    const path = join(folder, entry.name);
    const { at } = open(await readFile(path), match[1] as Kind, secret);
    if (now - at > maxAge) {
      await unlink(path);
      removed++;
    }
  }
  return removed;
}
