import { readFileSync } from "node:fs";
import {
  Environment,
  SignedDataVerifier,
  VerificationException,
  VerificationStatus,
} from "@apple/app-store-server-library";
import { z } from "zod";
import { SharedFailure as Failure } from "./sharedSession";

export const products = {
  Individual: "app.sidewave.plus.individual.monthly",
  Duo: "app.sidewave.plus.duo.monthly",
} as const;
export type Plan = keyof typeof products;
export type Channel = "Sandbox" | "Production" | "Demo" | "Disabled";
export const bundle = "app.sidewave.sidewave";
export function channel(): Channel {
  const env = process.env.SIDEWAVE_STORE;
  if (env === "Demo" && process.env.NODE_ENV !== "production") return env;
  if (env === "Sandbox" || env === "Production") return env;
  return "Disabled";
}
let trusted: SignedDataVerifier | undefined;
let configured: string | undefined;
function verifier(mode: Channel) {
  if (mode !== "Sandbox" && mode !== "Production")
    throw new Failure(503, "Apple billing is not enabled on this server.");
  const appId = Number(process.env.APPLE_APP_ID);
  if (mode === "Production" && (!Number.isSafeInteger(appId) || appId < 1))
    throw new Failure(503, "The App Store configuration is incomplete.");
  const key = mode + ":" + appId;
  if (!trusted || configured !== key) {
    const root = readFileSync(new URL("../certs/AppleRootCA-G3.cer", import.meta.url));
    trusted = new SignedDataVerifier(
      [root],
      true,
      mode === "Sandbox" ? Environment.SANDBOX : Environment.PRODUCTION,
      bundle,
      mode === "Production" ? appId : undefined,
    );
    configured = key;
  }
  return trusted;
}
export const planFor = (product: string): Plan => {
  if (product === products.Individual) return "Individual";
  if (product === products.Duo) return "Duo";
  throw new Failure(400, "Unsupported subscription product.");
};
export type StoreEvent = {
  mode: Exclude<Channel, "Disabled">;
  original: string;
  transaction: string;
  product: string;
  token: string;
  occurred: number;
  purchased: number;
  expires: number;
  signed: number;
  eventId: string;
  kind: string;
  revoked: boolean;
  renewal?: { signed: number; auto: boolean | null; grace: number | null };
};
const date = z.number().int().positive().max(8640000000000000);
const identity = z.string().regex(/^[0-9]{1,40}$/);
const token = z
  .string()
  .uuid()
  .transform((v) => v.toLowerCase());
const payload = z.object({
  environment: z.enum(["Sandbox", "Production"]),
  bundleId: z.literal(bundle),
  transactionId: identity,
  originalTransactionId: identity,
  productId: z.string(),
  appAccountToken: token,
  type: z.literal("Auto-Renewable Subscription"),
  inAppOwnershipType: z.literal("PURCHASED"),
  signedDate: date,
  purchaseDate: date,
  expiresDate: date,
  revocationDate: date.optional(),
  isUpgraded: z.boolean().optional(),
});
const renewal = z.object({
  originalTransactionId: identity,
  environment: z.string(),
  signedDate: date,
  appAccountToken: token.optional(),
  autoRenewStatus: z.union([z.literal(0), z.literal(1)]),
  gracePeriodExpiresDate: date.optional(),
});
const invalid = () => new Failure(400, "Apple could not verify this subscription.");
type Notice = { id: string; kind: string; occurred: number; status?: number; renewal?: unknown };
// Translate only after the Apple library has verified the outer and nested signatures.
export function appleEvent(mode: Channel, decoded: unknown, notice?: Notice): StoreEvent {
  const result = payload.safeParse(decoded);
  if (!result.success) throw invalid();
  const d = result.data;
  if (
    d.environment !== mode ||
    d.expiresDate <= d.purchaseDate ||
    d.purchaseDate > Date.now() + 300000 ||
    d.signedDate > Date.now() + 300000 ||
    d.purchaseDate > d.signedDate + 300000
  )
    throw invalid();
  planFor(d.productId);
  const revoked =
    !!d.revocationDate ||
    d.isUpgraded === true ||
    notice?.status === 5 ||
    ["REFUND", "REVOKE"].includes(notice?.kind ?? "");
  const event: StoreEvent = {
    mode: d.environment,
    token: d.appAccountToken,
    product: d.productId,
    original: d.originalTransactionId,
    transaction: d.transactionId,
    signed: d.signedDate,
    purchased: d.purchaseDate,
    expires: d.expiresDate,
    occurred: notice?.occurred ?? d.revocationDate ?? d.purchaseDate,
    revoked,
    kind: notice?.kind ?? (revoked ? "REVOKE" : "PURCHASE"),
    eventId: notice ? "notice:" + notice.id : "transaction:" + d.transactionId + ":" + d.signedDate,
  };
  if (notice?.renewal) {
    const info = renewal.safeParse(notice.renewal);
    if (
      !info.success ||
      info.data.environment !== mode ||
      info.data.originalTransactionId !== event.original ||
      (info.data.appAccountToken && info.data.appAccountToken !== event.token)
    )
      throw invalid();
    event.renewal = {
      signed: info.data.signedDate,
      auto: info.data.autoRenewStatus === 1,
      grace: notice.status === 4 ? (info.data.gracePeriodExpiresDate ?? null) : null,
    };
  }
  if (
    notice &&
    (notice.status === 2 ||
      notice.status === 3 ||
      notice.kind === "GRACE_PERIOD_EXPIRED" ||
      notice.kind === "EXPIRED")
  ) {
    event.expires = Math.min(d.expiresDate, notice.occurred);
    event.renewal = { signed: notice.occurred, auto: event.renewal?.auto ?? null, grace: null };
  }
  return event;
}
export async function verifyApple(
  mode: Channel,
  compact: string,
  webhook: boolean,
): Promise<StoreEvent | null> {
  const v = verifier(mode);
  try {
    if (!webhook) return appleEvent(mode, await v.verifyAndDecodeTransaction(compact));
    const n = await v.verifyAndDecodeNotification(compact);
    if (n.notificationType === "TEST") return null;
    if (!n.data?.signedTransactionInfo || !n.notificationUUID || !n.signedDate || !n.notificationType)
      throw invalid();
    const d = await v.verifyAndDecodeTransaction(n.data.signedTransactionInfo);
    const info = n.data.signedRenewalInfo
      ? await v.verifyAndDecodeRenewalInfo(n.data.signedRenewalInfo)
      : undefined;
    return appleEvent(mode, d, {
      id: n.notificationUUID,
      kind: n.notificationType,
      occurred: n.signedDate,
      status: n.data.status,
      renewal: info,
    });
  } catch (e) {
    if (e instanceof Failure) throw e;
    if (
      e instanceof VerificationException &&
      e.status === VerificationStatus.RETRYABLE_VERIFICATION_FAILURE
    )
      throw new Failure(503, "Apple verification is temporarily unavailable. Try again.");
    throw invalid();
  }
}
