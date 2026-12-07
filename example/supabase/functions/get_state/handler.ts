/**
 * get_state handler — where the caller's update log is now.
 *
 * POST body: `{}`; the caller is the signed-in user of the Authorization
 * header (anonymous sign-in, then the join_demo RPC once).
 *
 * Response: `{ user_id, pts, date }`: the caller's newest pts (0 before any
 * update) and the server's time in Unix seconds. A device without a sync
 * state keeps this pts and loads its chat list (load_dialogs answers a
 * state of its own in the same snapshot, which is the better start).
 *
 * Needs migrations 20261207000000–20261207000200 (account sync).
 * Errors: unauthorized (not signed in or not joined), database_error.
 */

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { jsonResponse } from "../_shared/errors.ts";
import { rpcErrorResponse } from "../_shared/user_rpc.ts";

export type GetStateRequest = Record<string, never>;

export async function handleGetState(
  supabase: SupabaseClient,
  _body: GetStateRequest,
): Promise<Response> {
  const { data, error } = await supabase.rpc("get_state");
  if (error) return rpcErrorResponse(error);
  return jsonResponse(data);
}
