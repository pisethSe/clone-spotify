import { z } from "zod";
import { listenerState, type ListenerState } from "../../helpers/listenerState";

export const schema = z.object({
  revision: z.number().int().min(0).max(2147483646),
  data: listenerState,
}).strict();
export type OutputType = { revision: number };

export class LibraryConflict extends Error {}

export async function postListenerState(revision: number, data: ListenerState, account?:number): Promise<OutputType> {
  const response = await fetch("/_api/account/library", {
    method: "POST",
    credentials: "include",
    headers: { "Content-Type": "application/json", ...(account?{"X-Sidewave-Account":String(account)}:{}) },
    body: JSON.stringify({ revision, data }),
  });
  if (response.status === 409) throw new LibraryConflict("Your account changed on another device.");
  if (!response.ok) throw new Error("Could not save your account library.");
  return z.object({ revision: z.number().int().positive() }).parse(await response.json());
}
