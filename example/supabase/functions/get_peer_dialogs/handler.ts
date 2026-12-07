/**
 * get_peer_dialogs handler — the caller's chat list entries of some chats.
 *
 * POST body: `{ chat_ids }`, 1 to 100 chat ids: chats an update named that
 * the device has no entry for, or whose counters it cannot derive. Ask
 * once for a batch, not per chat.
 *
 * Response: `{ dialogs: [ DialogJson ], state: { pts, date } }`, in the
 * list's order. A chat the caller is not in is left out (the device drops
 * its entry). DialogJson: README "Account sync".
 *
 * Errors: unauthorized, malformed_frame, database_error.
 */

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { errorResponse, jsonResponse } from "../_shared/errors.ts";
import { rpcErrorResponse } from "../_shared/user_rpc.ts";

export interface GetPeerDialogsRequest {
  chat_ids?: number[];
}

export async function handleGetPeerDialogs(
  supabase: SupabaseClient,
  body: GetPeerDialogsRequest,
): Promise<Response> {
  const ids = body.chat_ids;
  if (!Array.isArray(ids) || !ids.every((id) => Number.isInteger(id))) {
    return errorResponse(
      "malformed_frame",
      "chat_ids required, an array of whole numbers",
    );
  }
  const { data, error } = await supabase.rpc("get_peer_dialogs", {
    p_chat_ids: ids,
  });
  if (error) return rpcErrorResponse(error);
  return jsonResponse(data);
}
