import { db } from "../../helpers/db";
import { getServerUserSession } from "../../helpers/getServerUserSession";
import { NotAuthenticatedError, setServerSession } from "../../helpers/getSetServerSession";
import { listenerState } from "../../helpers/listenerState";

export async function handle(request: Request) {
  const headers = { "Cache-Control": "no-store", Vary: "Cookie" };
  try {
    const { user, session } = await getServerUserSession(request);
    const expected=request.headers.get("X-Sidewave-Account");
    if(expected!==null && expected!==String(user.id))return Response.json({error:"Account changed."},{status:403,headers});
    if (session.passwordChangeRequired) return Response.json({ error: "Change your password first." }, { status: 403, headers });
    const record = await db.selectFrom("sidewaveListenerState")
      .select(["revision", "data"]).where("userId", "=", user.id).executeTakeFirst();
    const response = Response.json(
      record ? { revision: record.revision, data: listenerState.parse(record.data) } : { revision: 0, data: null },
      { headers },
    );
    await setServerSession(response, {
      id: session.id,
      createdAt: session.createdAt,
      lastAccessed: session.lastAccessed.getTime(),
    });
    return response;
  } catch (error) {
    const unauthorized = error instanceof NotAuthenticatedError;
    return Response.json({ error: unauthorized ? "Sign in to continue." : "Could not load your account library." }, { status: unauthorized ? 401 : 500, headers });
  }
}
