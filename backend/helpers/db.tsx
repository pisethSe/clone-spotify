import { pg_trgm } from "@electric-sql/pglite/contrib/pg_trgm";
import { Kysely, CamelCasePlugin } from "kysely";
import { KyselyPGlite } from "kysely-pglite";
import { readFile } from "node:fs/promises";
import { item } from "../endpoints/catalog_GET.schema";
import type { DB } from "./schema";

const directory = process.env.SIDEWAVE_DATA || "./.data";
const instance = await KyselyPGlite.create(directory, { extensions: { pg_trgm } });
export const database = instance.client;
for (const name of [
  "000_local.sql",
  "001_feedback.sql",
  "002_catalog.sql",
  "003_shared_playlists.sql",
  "004_community.sql",
  "005_creator.sql",
  "006_subscriptions.sql",
  "007_listening.sql",
  "008_account_controls.sql",
  "009_search.sql",
  "010_party.sql",
  "011_messaging.sql",
  "012_artists.sql",
  "013_listener_mixes.sql",
  "014_music_previews.sql",
]) {
  await instance.client.exec(await readFile(new URL("../postgres/" + name, import.meta.url), "utf8"));
}
export const db = new Kysely<DB>({ dialect: instance.dialect, plugins: [new CamelCasePlugin()] });

// Import the same catalog that ships with Flutter. Audio and artwork stay
// on Apple's servers. Rerunning the seed preserves local editorial changes.
const previews = item.array().parse(JSON.parse(
  await readFile(new URL("../../assets/catalog/music.json", import.meta.url), "utf8"),
));
await db.transaction().execute(async (tx) => {
  await tx.insertInto("sidewaveArtists").values(previews.map((r) => ({
    id: r.artistId, name: r.artist, initials: r.artistMark, bio: r.artistBio,
    genre: r.artistGenre, color: r.artistColor,
  }))).onConflict((c) => c.column("id").doNothing()).execute();
  await tx.insertInto("sidewaveAlbums").values(previews.map((r) => ({
    id: r.albumId, artistId: r.artistId, title: r.album, kind: r.kind, color: r.color,
  }))).onConflict((c) => c.column("id").doNothing()).execute();
  await tx.insertInto("sidewaveTracks").values(previews.map((r, i) => ({
    id: r.id, albumId: r.albumId, title: r.title, genre: r.genre,
    durationMs: r.durationMs, previewPath: r.audio, trackNumber: r.trackNumber,
    sortOrder: 1000 + i, published: true,
  }))).onConflict((c) => c.column("id").doNothing()).execute();
});
