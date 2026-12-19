import { EventEmitter } from "node:events";
import { randomUUID } from "node:crypto";
import { getServerUserSession } from "./getServerUserSession";
import { NotAuthenticatedError } from "./getSetServerSession";

// A hint contains no message data. Always reload under the current credentials.
// A timeout also refreshes clients after a restart or a write in another process.
const events = new EventEmitter();
const cursors = new Map<number, string>();
const initial = randomUUID();
export const cursor = (user: number) => cursors.get(user) ?? initial;
export function signal(user: number) {
  if (cursors.size >= 10000) cursors.delete(cursors.keys().next().value!);
  cursors.set(user, randomUUID());
  events.emit(String(user));
}
export async function changes(request: Request) {
  const reply = (body: object, status = 200) =>
    Response.json(body, { status, headers: { "Cache-Control": "private, no-store", Vary: "Cookie" } });
  try {
    const { user, session } = await getServerUserSession(request);
    if (session.passwordChangeRequired || request.headers.get("X-Sidewave-Account") !== String(user.id))
      return reply({ error: "Check the signed-in account." }, 403);
    const key = String(user.id);
    if (events.listenerCount(key) >= 8) return reply({ error: "Too many live views." }, 429);
    const last = new URL(request.url).searchParams.get("after");
    if (last === cursor(user.id) && !request.signal.aborted)
      await new Promise<void>((resolve) => {
        function done() {
          clearTimeout(timeout);
          events.off(key, done);
          request.signal.removeEventListener("abort", done);
          resolve();
        }
        const timeout = setTimeout(done, 7000);
        events.once(key, done);
        request.signal.addEventListener("abort", done, { once: true });
      });
    return reply({ changed: last !== cursor(user.id) });
  } catch (e) {
    return reply({ error: "Live updates unavailable." }, e instanceof NotAuthenticatedError ? 401 : 503);
  }
}
