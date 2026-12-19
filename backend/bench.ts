// Local-only sequential smoke benchmark. Run on a development machine with a free port.
import { fork } from "node:child_process";
import { setTimeout as wait } from "node:timers/promises";
import { fileURLToPath } from "node:url";

const port = process.env.BENCH_PORT || "8893";
if (!/^\d{4,5}$/.test(port) || Number(port) > 65535) throw Error("Invalid port.");
const api = fork(fileURLToPath(new URL("./server.ts", import.meta.url)), [], {
  execArgv: ["--import", "tsx"],
  env: { ...process.env, SIDEWAVE_DATA: "memory://", PORT: port },
  silent: true,
});
try {
  await new Promise<void>((resolve, reject) => {
    const timer = setTimeout(() => reject(Error("Local server did not start.")), 30000);
    api.once("exit", () => {
      clearTimeout(timer);
      reject(Error("Cannot start local benchmark. Check BENCH_PORT."));
    });
    api.stdout!.on("data", (chunk) => {
      if (String(chunk).includes("Sidewave development server")) {
        clearTimeout(timer);
        resolve();
      }
    });
  });
  for (const route of ["health", "catalog"]) {
    const timings: number[] = [];
    for (let i = 0; i < 55; i++) {
      const start = performance.now();
      const response = await fetch("http://127.0.0.1:" + port + "/_api/" + route, { redirect: "error" });
      if (!response.ok) throw Error("Failure on " + route);
      await response.json();
      if (i >= 5) timings.push(performance.now() - start);
    }
    timings.sort((a, b) => a - b);
    console.log(
      JSON.stringify({
        route,
        samples: timings.length,
        medianMs: Number(timings[24].toFixed(2)),
        p95Ms: Number(timings[47].toFixed(2)),
      }),
    );
    await wait(100);
  }
} finally {
  api.kill();
}
