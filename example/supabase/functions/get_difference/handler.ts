/**
 * get_difference handler — the caller's updates after a pts.
 *
 * POST body: `{ pts, limit?, total_limit? }`. `pts` is the last pts the
 * device applied (0 or more). `limit` (1–1000, default 200) is the most
 * updates one answer lists. `total_limit` (1 or more, optional) is sent on
 * the first difference after a launch (5000 on Wi-Fi, 1000 otherwise):
 * past it the device is better off reloading its chat list.
 *
 * Response:
 * ```json
 * { "updates": [ { "pts": 8, "pts_count": 1, "kind": "new_message",
 *                  "chat_id": 3, "message_id": 41, "payload": { … },
 *                  "at": "2026-12-07T10:00:00.123456+00:00" } ],
 *   "state": { "pts": 8, "date": 1796630400 },
 *   "slice": false, "too_long": false }
 * ```
 * - Complete (`slice: false`): every update after `pts`; `state` is the
 *   present one. Empty `updates` when nothing happened.
 * - Slice (`slice: true`): the first `limit` of them; `state.pts` is the
 *   last listed: apply, store, ask again from it.
 * - Too long (`too_long: true`, no updates): `pts` is behind the purge
 *   horizon (30 days), more than `total_limit` updates follow it, or it is
 *   ahead of the server. `state` is the present one; reload the chat list,
 *   keep the cached rows, start from it.
 *
 * An update is the user_updates row as Realtime sends its INSERT (without
 * user_id): one DTO for both. Kinds and payloads: README "Account sync".
 * The rows and the state come from one snapshot: no update at or below
 * `state.pts` can arrive later.
 *
 * Errors: unauthorized, malformed_frame (a field missing, not a whole
 * number, or out of range), database_error.
 */

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { errorResponse, jsonResponse } from "../_shared/errors.ts";
import { isOptionalInt, rpcErrorResponse } from "../_shared/user_rpc.ts";

export interface GetDifferenceRequest {
  pts?: number;
  limit?: number;
  total_limit?: number;
}

export async function handleGetDifference(
  supabase: SupabaseClient,
  body: GetDifferenceRequest,
): Promise<Response> {
  if (body.pts == null || !Number.isInteger(body.pts)) {
    return errorResponse("malformed_frame", "pts required, a whole number");
  }
  if (!isOptionalInt(body.limit) || !isOptionalInt(body.total_limit)) {
    return errorResponse(
      "malformed_frame",
      "limit and total_limit must be whole numbers when present",
    );
  }
  const { data, error } = await supabase.rpc("get_difference", {
    p_pts: body.pts,
    p_limit: body.limit ?? undefined,
    p_total_limit: body.total_limit ?? undefined,
  });
  if (error) return rpcErrorResponse(error);
  return jsonResponse(data);
}
