import { z } from "zod";
import { db } from "../../helpers/db";
import { sharedRequest, SharedFailure as Failure } from "../../helpers/sharedSession";
import { applyVerified, entitlement, snapshot, simulate, share } from "../../helpers/entitlements";
import { verifyApple, channel } from "../../helpers/appleStore";
import { nightGarden } from "../../helpers/plusTrack";
import { parseRange } from "../../media";

const compact = z.string().min(16).max(96000);
const actions = z.discriminatedUnion("action", [
  z.object({ action: z.literal("verify"), transaction: compact }).strict(),
  z.object({ action: z.literal("purchase"), plan: z.enum(["Individual", "Duo"]) }).strict(),
  z.object({ action: z.enum(["renew", "cancel", "refund", "expire"]) }).strict(),
  z
    .object({
      action: z.enum(["invite", "accept", "leave"]),
      handle: z
        .string()
        .trim()
        .toLowerCase()
        .regex(/^[a-z0-9_]{3,24}$/),
    })
    .strict(),
]);
const body = async (req: Request) => {
  if (req.headers.get("content-type")?.split(";")[0] !== "application/json")
    throw new Failure(415, "Expected JSON.");
  const text = await req.text();
  if (text.length > 128000) throw new Failure(413, "Request too large.");
  try {
    return JSON.parse(text);
  } catch {
    throw new Failure(400, "Expected a JSON object.");
  }
};

export function membership(req: Request) {
  return sharedRequest(req, async (user) => {
    const mode = channel();
    if (req.method === "GET") return db.transaction().execute((tx) => snapshot(tx, user, mode));
    const result = actions.safeParse(await body(req));
    if (!result.success) throw new Failure(400, "Check the plan or listener handle.");
    const data = result.data;
    if (data.action === "verify") {
      const e = await verifyApple(mode, data.transaction, false);
      if (!e) throw new Failure(400, "Unable to verify this purchase.");
      await applyVerified(e, user);
    }
    return db.transaction().execute(async (tx) => {
      if ("handle" in data) await share(tx, user, mode, data.action, data.handle);
      else if (data.action !== "verify")
        await simulate(tx, user, data.action, "plan" in data ? data.plan : undefined);
      return snapshot(tx, user, mode);
    });
  });
}

export async function appleNotifications(req: Request) {
  try {
    const payload = z
      .object({ signedPayload: compact })
      .strict()
      .safeParse(await body(req));
    if (!payload.success) throw new Failure(400, "Invalid notification.");
    const e = await verifyApple(channel(), payload.data.signedPayload, true);
    if (e) await applyVerified(e);
    return Response.json({ ok: true });
  } catch (e) {
    return Response.json(
      { error: "Notification not accepted." },
      { status: e instanceof Failure ? e.status : 500 },
    );
  }
}

export function plusAudio(req: Request) {
  return sharedRequest(req, async (user) => {
    const access = await db.transaction().execute((tx) => entitlement(tx, user, channel()));
    if (!access.access) throw new Failure(403, "An active Plus plan is required.");
    const audio = nightGarden(),
      range = req.headers.get("range");
    const part = range ? parseRange(range, audio.length) : { from: 0, to: audio.length - 1 };
    if (!part)
      return new Response(null, { status: 416, headers: { "Content-Range": "bytes */" + audio.length } });
    const { from, to } = part;
    return new Response(req.method === "HEAD" ? null : new Uint8Array(audio.subarray(from, to + 1)), {
      status: range ? 206 : 200,
      headers: {
        "Content-Type": "audio/wav",
        "Accept-Ranges": "bytes",
        "Content-Length": String(to - from + 1),
        ...(range ? { "Content-Range": "bytes " + from + "-" + to + "/" + audio.length } : {}),
      },
    });
  });
}
