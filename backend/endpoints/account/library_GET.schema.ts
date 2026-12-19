import { z } from "zod";
import { listenerState, type ListenerSnapshot } from "../../helpers/listenerState";

export const schema = z.object({});
export type OutputType = ListenerSnapshot;

export async function getListenerState(signal?: AbortSignal, account?:number): Promise<OutputType> {
  const response = await fetch("/_api/account/library", { credentials: "include", signal, headers:account?{"X-Sidewave-Account":String(account)}:undefined });
  if (!response.ok) throw new Error("Could not load your account library.");
  return z.object({
    revision: z.number().int().nonnegative(),
    data: listenerState.nullable(),
  }).parse(await response.json());
}
