import { getUrl } from "@floot/storage";
// Only this fixed sample pack can be downloaded in the development preview.
export async function handle(_request: Request) {
  const asset = await getUrl({
    visibility: "private",
    filename: "98acc39c-cd26-44f8-80f8-12e122f32b42-Sidewave-samples.bin",
    expiresInSeconds: 120,
  });
  if (!asset.ok) return new Response("Unavailable", { status: 503 });
  const r = await fetch(asset.url);
  if (!r.ok) return new Response("Unable to retrieve samples", { status: 502 });
  return new Response(r.body, {
    headers: {
      "Content-Type": "application/octet-stream",
      "Cache-Control": "private, no-store",
      "Content-Disposition": "attachment; filename=Sidewave-samples.bin",
    },
  });
}
