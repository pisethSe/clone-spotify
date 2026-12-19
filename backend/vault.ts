import { pg_trgm } from "@electric-sql/pglite/contrib/pg_trgm";
import { PGlite } from "@electric-sql/pglite";
import { stat } from "node:fs/promises";
import { join } from "node:path";
import { backup, restore, prune } from "./helpers/vault";

const [action, first, second, third] = process.argv.slice(2);
const secret = process.env.SIDEWAVE_BACKUP_KEY ?? "";
if (secret.length < 32) throw Error("Set SIDEWAVE_BACKUP_KEY before using the backup tool.");
const source = process.env.SIDEWAVE_DATA || "./.data";
if (action === "restore" && first && second && third)
  console.log("Restored into a new directory", await restore(first, second, third, secret));
else if (action === "prune" && first) console.log("Expired backups removed", await prune(first, secret));
else if ((action === "backup" || action === "erasures") && first) {
  if (!(await stat(join(source, "PG_VERSION"))).isFile())
    throw Error("Select an existing Sidewave database.");
  const db = await PGlite.create(source, {extensions:{pg_trgm}});
  try {
    console.log(await backup(db, action === "backup" ? "data" : "list", first, secret));
  } finally {
    await db.close();
  }
} else throw Error("Expected backup DIR, erasures DIR, restore BACKUP ERASURES NEW_DIR or prune DIR.");
