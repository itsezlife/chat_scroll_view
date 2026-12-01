/**
 * delete_message handler — delete the sender's message for everyone.
 *
 * POST body: `{ chat_id, message_id? , client_message_id?, sender_id? }`
 * (sender_id defaults to 1). The message is named by `message_id`, or by
 * the `client_message_id` it was sent under (a delete made while it was on
 * its way, sent once its send landed). The row is kept, flagged DELETED,
 * its content, rich content and extra cleared: its id is never reused,
 * load_messages leaves it out and changes_since reports it as a delete.
 * Response: `{ deleted: true, id }` (`id` null when no row was found).
 *
 * Idempotent: a message deleted already, or one the server never stored
 * (deleted before, or a send that never landed), answers deleted and
 * writes nothing, so a client may resend after a lost answer.
 * Errors: malformed_frame, forbidden (another sender's message),
 * database_error.
 */

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { errorResponse, jsonResponse } from "../_shared/errors.ts";
import { hasMessageFlag, MessageFlags } from "../_shared/protocol.ts";

export interface DeleteRequest {
  chat_id?: number;
  message_id?: number;
  client_message_id?: string;
  sender_id?: number;
}

const MAX_ID_LENGTH = 64;

function isClientId(value: unknown): value is string {
  return typeof value === "string" && value.length >= 1 &&
    value.length <= MAX_ID_LENGTH;
}

export async function handleDeleteMessage(
  supabase: SupabaseClient,
  body: DeleteRequest,
): Promise<Response> {
  const chatId = body.chat_id;
  const senderId = body.sender_id ?? 1;

  if (chatId == null || !Number.isInteger(chatId)) {
    return errorResponse("malformed_frame", "chat_id required");
  }
  const byId = body.message_id;
  const byClientId = body.client_message_id;
  if ((byId == null) === (byClientId == null)) {
    return errorResponse(
      "malformed_frame",
      "exactly one of message_id and client_message_id required",
    );
  }
  if (byId != null && !Number.isInteger(byId)) {
    return errorResponse("malformed_frame", "message_id must be an integer");
  }
  if (byClientId != null && !isClientId(byClientId)) {
    return errorResponse(
      "malformed_frame",
      "client_message_id must be 1-64 characters",
    );
  }

  let query = supabase.from("messages").select("*").eq("chat_id", chatId);
  query = byId != null
    ? query.eq("id", byId)
    : query.eq("sender_id", senderId).eq("client_message_id", byClientId);
  const { data: row, error: readErr } = await query.maybeSingle();
  if (readErr) {
    return errorResponse("database_error", readErr.message);
  }
  // Gone already: a resend of a delete applied before.
  if (!row) {
    return jsonResponse({ deleted: true, id: null });
  }
  if (row.sender_id !== senderId) {
    return errorResponse("forbidden", "Only the sender deletes a message");
  }
  if (hasMessageFlag(row.flags, MessageFlags.DELETED)) {
    return jsonResponse({ deleted: true, id: row.id });
  }

  const { error } = await supabase
    .from("messages")
    .update({
      flags: row.flags | MessageFlags.DELETED,
      content: "",
      rich_content: null,
      extra: null,
    })
    .eq("chat_id", chatId)
    .eq("id", row.id)
    .select("id")
    .single();
  if (error) {
    return errorResponse("database_error", error.message);
  }
  return jsonResponse({ deleted: true, id: row.id });
}
