import { listenerMixes } from "./endpoints/account/mixes";
import { changes } from "./helpers/live";
import { preferences } from "./endpoints/account/notifications";
import { health } from "./helpers/operations";
import { privacy } from "./endpoints/account/privacy";
import { recoveryHandler } from "./helpers/recovery";
import { devices, rooms, friendActivity } from "./endpoints/account/listening";
import { membership, appleNotifications, plusAudio } from "./endpoints/account/membership";
import { getClips, changeClip, uploadClip } from "./endpoints/account/clips";
import { handle as getSocial } from "./endpoints/account/social_GET";
import { handle as postSocial } from "./endpoints/account/social_POST";
import { handle as getShared } from "./endpoints/account/shared_GET";
import { handle as postShared } from "./endpoints/account/shared_POST";
import { audience } from "./endpoints/artistAudience";
import { trends } from "./endpoints/searchTrends";
import { handle as catalog } from "./endpoints/catalog_GET";
import { handle as library } from "./endpoints/account/library_GET";
import { handle as save } from "./endpoints/account/library_POST";
import { handle as feedback } from "./endpoints/account/feedback_POST";
import { handle as register } from "./endpoints/auth/register_with_password_POST";
import { handle as login } from "./endpoints/auth/login_with_password_POST";
import { handle as logout } from "./endpoints/auth/logout_POST";
import { handle as session } from "./endpoints/auth/session_GET";
const handlers = new Map<string, (request: Request) => Promise<Response>>([
  ["GET /_api/health", health],
  ["POST /_api/account/mixes", listenerMixes],
  ["GET /_api/account/changes",changes],
  ["POST /_api/account/notifications",preferences],
  ["POST /_api/account/privacy", privacy],
  ["POST /_api/account/recovery", recoveryHandler()],
  ["POST /_api/account/devices", devices],
  ["POST /_api/account/rooms", rooms],
  ["POST /_api/account/friend-activity", friendActivity],
  ["GET /_api/account/membership", membership],
  ["POST /_api/account/membership", membership],
  ["POST /_api/apple/notifications", appleNotifications],
  ["GET /_api/account/plus.wav", plusAudio],
  ["HEAD /_api/account/plus.wav", plusAudio],
  ["GET /_api/account/clips", getClips],
  ["HEAD /_api/account/clips", getClips],
  ["POST /_api/account/clips", changeClip],
  ["POST /_api/account/clips/upload", uploadClip],
  ["GET /_api/account/social", getSocial],
  ["POST /_api/account/social", postSocial],
  ["GET /_api/account/shared", getShared],
  ["POST /_api/account/shared", postShared],
  ["GET /_api/catalog", catalog],
  ["GET /_api/catalog/audience", audience],
  ["GET /_api/catalog/trends", trends],
  ["GET /_api/account/library", library],
  ["POST /_api/account/library", save],
  ["POST /_api/account/feedback", feedback],
  ["POST /_api/auth/register_with_password", register],
  ["POST /_api/auth/login_with_password", login],
  ["POST /_api/auth/logout", logout],
  ["GET /_api/auth/session", session],
]);
export async function resolveApi(request: Request) {
  const handler = handlers.get(request.method + " " + new URL(request.url).pathname);
  return handler ? handler(request) : Response.json({ error: "Unknown endpoint" }, { status: 404 });
}
