/**
 * changes_since handler — what changed in a chat since a client's cursor,
 * for the catch-up after a reconnect.
 *
 * POST body: `{ chat_id, cursor? }`. `cursor` is the opaque string a
 * previous answer gave ("<microseconds>:<id>" of the last change); without
 * one the client has none yet.
 *
 * Response:
 * ```json
 * { "changes": [ { "id": 5, "deleted": false, "message": MessageJson },
 *                { "id": 6, "deleted": true } ],
 *   "cursor": "1764583200123456:6", "too_far": false }
 * ```
 * Changes are oldest first, at most one per message (its latest): a message
 * sent or edited (any UPDATE, edit_message's included) carries its row; a
 * message removed (a tombstone) or flagged DELETED is `deleted`. A change of
 * a message's reactions, or its content opened, lists the message too, and a
 * caller signed in and in the chat gets each message's `reactions` and
 * `content_opened` (attachReactions, attachOpened). `cursor` is
 * the one to send next time (the same one when nothing changed).
 *
 * `too_far: true` with no changes and the chat's present cursor when the
 * server cannot list the changes: no cursor was sent, the cursor is from
 * before the purge horizon (tombstones older than the retention window are
 * purged by purge_message_tombstones, which records how far), or more than
 * MAX_CHANGES changed. The client then keeps its rows and revalidates what
 * it shows.
 *
 * Needs migration 20261203000000_message_changes.sql (changed_at,
 * message_tombstones, message_changes_since, message_changes_head,
 * message_changes_horizon_us).
 * Errors: malformed_frame, chat_not_found, database_error.
 */

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { errorResponse, jsonResponse } from "../_shared/errors.ts";
import {
  type MessageJson,
  type MessageRow,
  rowToMessageJson,
} from "../_shared/protocol.ts";
import { attachOpened } from "../_shared/opened.ts";
import { attachReactions } from "../_shared/reactions.ts";

export interface ChangesRequest {
  chat_id?: number;
  cursor?: string;
}

/** The most changes one answer lists; more is too far. */
export const MAX_CHANGES = 500;

const CURSOR = /^(\d{1,16}):(\d{1,10})$/;

/** A row of message_changes_since. */
interface ChangeRow {
  id: number;
  deleted: boolean;
  message: MessageRow | null;
  cursor: string;
}

export async function handleChangesSince(
  supabase: SupabaseClient,
  body: ChangesRequest,
  caller: SupabaseClient | null = null,
): Promise<Response> {
  const chatId = body.chat_id;
  if (chatId == null || !Number.isInteger(chatId)) {
    return errorResponse("malformed_frame", "chat_id required");
  }
  let since: { us: number; id: number } | null = null;
  if (body.cursor != null) {
    const match = typeof body.cursor === "string"
      ? CURSOR.exec(body.cursor)
      : null;
    if (!match) {
      return errorResponse("malformed_frame", "cursor is not a cursor");
    }
    since = { us: Number(match[1]), id: Number(match[2]) };
  }

  const { count: chatCount, error: chatErr } = await supabase
    .from("chats")
    .select("id", { count: "exact", head: true })
    .eq("id", chatId);
  if (chatErr) {
    return errorResponse("database_error", chatErr.message);
  }
  if (!chatCount) {
    return errorResponse("chat_not_found", `Chat ${chatId} does not exist`);
  }

  const tooFar = async () => {
    const { data: head, error } = await supabase.rpc("message_changes_head", {
      p_chat_id: chatId,
    });
    if (error) return errorResponse("database_error", error.message);
    return jsonResponse({ changes: [], cursor: head as string, too_far: true });
  };

  if (since == null) return await tooFar();
  const { data: horizon, error: horizonErr } = await supabase.rpc(
    "message_changes_horizon_us",
  );
  if (horizonErr) {
    return errorResponse("database_error", horizonErr.message);
  }
  if (since.us < Number(horizon ?? 0)) return await tooFar();

  const { data, error } = await supabase.rpc("message_changes_since", {
    p_chat_id: chatId,
    p_since_us: since.us,
    p_since_id: since.id,
    p_limit: MAX_CHANGES + 1,
  });
  if (error) {
    return errorResponse("database_error", error.message);
  }
  const rows = (data ?? []) as ChangeRow[];
  if (rows.length > MAX_CHANGES) {
    return await tooFar();
  }

  // The latest change of each message wins; the order is the latest's.
  const latest = new Map<number, ChangeRow>();
  for (const row of rows) {
    latest.delete(row.id);
    latest.set(row.id, row);
  }
  const messages: MessageJson[] = [];
  const changes = [...latest.values()].map((row) => {
    if (row.deleted || row.message == null) {
      return { id: row.id, deleted: true };
    }
    const message = rowToMessageJson(row.message);
    messages.push(message);
    return { id: row.id, deleted: false, message };
  });
  const reactionsErr = await attachReactions(caller, chatId, messages);
  if (reactionsErr) {
    return errorResponse("database_error", reactionsErr.message);
  }
  const openedErr = await attachOpened(caller, chatId, messages);
  if (openedErr) {
    return errorResponse("database_error", openedErr.message);
  }
  return jsonResponse({
    changes,
    cursor: rows.length ? rows[rows.length - 1].cursor : body.cursor,
    too_far: false,
  });
}
