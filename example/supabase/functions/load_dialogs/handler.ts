/**
 * load_dialogs handler — a page of the caller's chat list.
 *
 * POST body: `{ limit?, offset? }`. `limit` (1–500, default 100) is the
 * most unpinned chats a page holds. Without `offset` it is the first page:
 * every pinned chat (by rank), then the newest others. A next page passes
 * the previous answer's `next_offset` (`{ date, chat_id }`) and holds only
 * unpinned chats after it.
 *
 * Order: pinned rank, then `order_date` (the newer of the top message's
 * date and the draft's) descending, then chat id descending.
 *
 * Response:
 * ```json
 * { "dialogs": [ DialogJson ], "next_offset": { "date": 1796630400,
 *   "chat_id": 3 } | null, "state": { "pts": 8, "date": 1796630400 } }
 * ```
 * `state` is the caller's pts in the same snapshot as the list: a device
 * without a sync state (first launch, or after too long) keeps it with the
 * first page and asks get_difference from it. DialogJson: README
 * "Account sync".
 *
 * Errors: unauthorized, malformed_frame, database_error.
 */

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { errorResponse, jsonResponse } from "../_shared/errors.ts";
import { isOptionalInt, rpcErrorResponse } from "../_shared/user_rpc.ts";

export interface LoadDialogsRequest {
  limit?: number;
  offset?: { date?: number; chat_id?: number } | null;
}

export async function handleLoadDialogs(
  supabase: SupabaseClient,
  body: LoadDialogsRequest,
): Promise<Response> {
  if (!isOptionalInt(body.limit)) {
    return errorResponse("malformed_frame", "limit must be a whole number");
  }
  const offset = body.offset ?? null;
  if (
    offset !== null &&
    (typeof offset !== "object" || !Number.isInteger(offset.date) ||
      !Number.isInteger(offset.chat_id))
  ) {
    return errorResponse(
      "malformed_frame",
      "offset must be { date, chat_id } from a previous next_offset",
    );
  }
  const { data, error } = await supabase.rpc("load_dialogs", {
    p_limit: body.limit ?? undefined,
    p_offset_date: offset?.date,
    p_offset_chat_id: offset?.chat_id,
  });
  if (error) return rpcErrorResponse(error);
  return jsonResponse(data);
}
