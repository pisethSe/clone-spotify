// Local development only. Serve the built Flutter app and the API on ONE origin.
import { createServer } from "node:http";
import { randomBytes } from "node:crypto";
import { readFile } from "node:fs/promises";
import { resolve, sep, extname } from "node:path";
import { fileURLToPath } from "node:url";

process.env.JWT_SECRET = randomBytes(48).toString("hex");
const { maintain, ApiMetrics } = await import("./helpers/operations");
const metrics = new ApiMetrics();
let running = false;
async function housekeeping() {
  if (running) return;
  running = true;
  try {
    await maintain();
  } catch {
    console.error("sidewave.maintenance.failed");
  } finally {
    running = false;
  }
}
await housekeeping();
const {startPush}=await import("./helpers/push");
startPush();
setInterval(housekeeping, 15 * 60000).unref();
setInterval(() => {
  const counts = metrics.take();
  if (counts.requests) console.log(JSON.stringify(counts));
}, 60000).unref();
const { maxUpload } = await import("./helpers/clipMedia");
const { resolveApi } = await import("./routes");
const { media } = await import("./media");
const root = resolve(fileURLToPath(new URL("../build/web/", import.meta.url)));
const port = Number(process.env.PORT ?? 8080);
const types: Record<string, string> = {
  ".js": "application/javascript",
  ".html": "text/html",
  ".css": "text/css",
  ".json": "application/json",
  ".wasm": "application/wasm",
  ".png": "image/png",
  ".mp3": "audio/mpeg",
  ".otf": "font/otf",
  ".ttf": "font/ttf",
};
const server = createServer(async (req, res) => {
  try {
    const host = req.headers.host;
    if (!["localhost:" + port, "127.0.0.1:" + port].includes(host ?? "")) {
      res.writeHead(403).end();
      return;
    }
    const origin = "http://" + host;
    const url = new URL(req.url ?? "/", origin);
    if (url.origin !== origin) {
      res.writeHead(400).end();
      return;
    }
    if (url.pathname.startsWith("/_cdn/static/")) {
      await media(url.pathname, req, res);
      return;
    }
    if (url.pathname.startsWith("/_api/")) {
      const start = performance.now();
      res.once("finish", () => metrics.add(res.statusCode, performance.now() - start));
      if (req.headers.origin && req.headers.origin !== origin) {
        res.writeHead(403).end();
        return;
      }
      const headers = new Headers();
      for (const k of ["cookie", "content-type", "x-sidewave-account", "range"])
        if (req.headers[k]) headers.set(k, String(req.headers[k]));
      let body: Buffer | undefined;
      if (req.method === "POST") {
        const upload = url.pathname === "/_api/account/clips/upload";
        const limit = upload ? maxUpload : 400000;
        if (
          headers.get("content-type")?.split(";")[0] !==
          (upload ? "application/octet-stream" : "application/json")
        ) {
          res.writeHead(415).end();
          return;
        }
        const chunks: Buffer[] = [];
        let bytes = 0;
        for await (const chunk of req) {
          bytes += chunk.length;
          if (bytes > limit) {
            res.writeHead(413).end();
            return;
          }
          chunks.push(chunk);
        }
        body = Buffer.concat(chunks);
      }
      const cancellation = new AbortController();
      res.once("close",()=>cancellation.abort());
      const result = await resolveApi(
        new Request(url, { signal:cancellation.signal, method: req.method, headers, body: body ? new Uint8Array(body) : undefined }),
      );
      result.headers.forEach((v, k) => res.setHeader(k, v));
      if (!res.hasHeader("Cache-Control")) res.setHeader("Cache-Control", "no-store");
      res.writeHead(result.status).end(Buffer.from(await result.arrayBuffer()));
      return;
    }
    const file = resolve(
      root,
      "." + decodeURIComponent(url.pathname === "/" ? "/index.html" : url.pathname),
    );
    if (!file.startsWith(root + sep)) {
      res.writeHead(404).end();
      return;
    }
    const asset = await readFile(file).catch(() => null);
    if (!asset) {
      res.writeHead(404).end("Run flutter build web from the Flutter project first.");
      return;
    }
    res
      .writeHead(200, {
        "Content-Type": types[extname(file)] ?? "application/octet-stream",
        "Cache-Control": "no-cache",
      })
      .end(asset);
  } catch {
    res.writeHead(500).end("Request failed.");
  }
});
server.listen(port, "127.0.0.1", () => console.log("Sidewave development server http://127.0.0.1:" + port));
