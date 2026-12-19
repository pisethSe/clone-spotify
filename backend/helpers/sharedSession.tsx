import { getServerUserSession } from "./getServerUserSession";
import { NotAuthenticatedError, setServerSession } from "./getSetServerSession";

export class SharedFailure extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}
export async function sharedRequest(request: Request, work: (userId: number,sessionId:string) => Promise<unknown>) {
  const headers = { "Cache-Control": "private, no-store", Vary: "Cookie" };
  try {
    const { user, session } = await getServerUserSession(request);
    const expected = request.headers.get("X-Sidewave-Account");
    if (session.passwordChangeRequired || (expected !== null && expected !== String(user.id))) {
      throw new SharedFailure(403, "Check the signed-in account and try again.");
    }
    const value = await work(user.id,session.id);
    const response = value instanceof Response ? value : Response.json(value);
    for (const [key, header] of Object.entries(headers)) response.headers.set(key, header);
    await setServerSession(response, {
      id: session.id,
      createdAt: session.createdAt,
      lastAccessed: session.lastAccessed.getTime(),
    });
    return response;
  } catch (error) {
    const failure =
      error instanceof SharedFailure
        ? error
        : error instanceof NotAuthenticatedError
          ? new SharedFailure(401, "Sign in to continue.")
          : new SharedFailure(500, "Could not complete the request. Please try again.");
    return Response.json({ error: failure.message }, { status: failure.status, headers });
  }
}
