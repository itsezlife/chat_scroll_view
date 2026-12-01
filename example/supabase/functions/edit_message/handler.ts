/**
 * edit_message handler — replace a message's text and return MessageJson.
 *
 * POST body: `{ chat_id, content, edit_id, message_id? , client_message_id?, sender_id? }`
 * (sender_id defaults to 1). The message is named by `message_id`, or by
 * the `client_message_id` it was sent under (an edit made while it was on
 * its way). Sets content, updated_at = now, the EDITED flag and
 * last_edit_id. Response: `{ message: MessageJson }`.
 *
 * Idempotent per `edit_id` (1–64 characters): a message whose last_edit_id
 * is the request's answers as it stands and nothing is written, so a
 * client may resend after a lost answer. The client sends the edits of one
 * message one at a time, in order, so a resend never follows a later edit.
 * Errors: malformed_frame, message_too_large, message_not_found (also a
 * deleted message), forbidden (another sender's message), database_error.
 */

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { errorResponse, jsonResponse } from "../_shared/errors.ts";
import { hasMessageFlag, MessageFlags, rowToMessageJson } from "../_shared/protocol.ts";

export interface EditRequest {
  chat_id?: number;
  content?: string;
  edit_id?: string;
  message_id?: number;
  client_message_id?: string;
  sender_id?: number;
}

const MAX_CONTENT_LENGTH = 32_000;
const MAX_ID_LENGTH = 64;

function isClientId(value: unknown): value is string {
  return typeof value === "string" && value.length >= 1 &&
    value.length <= MAX_ID_LENGTH;
}

export async function handleEditMessage(
  supabase: SupabaseClient,
  body: EditRequest,
): Promise<Response> {
  const chatId = body.chat_id;
  const content = body.content?.trim() ?? "";
  const senderId = body.sender_id ?? 1;
  const editId = body.edit_id;

  if (chatId == null || !Number.isInteger(chatId)) {
    return errorResponse("malformed_frame", "chat_id required");
  }
  if (!isClientId(editId)) {
    return errorResponse("malformed_frame", "edit_id must be 1-64 characters");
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
  if (!content) {
    return errorResponse("malformed_frame", "content required");
  }
  if (content.length > MAX_CONTENT_LENGTH) {
    return errorResponse("message_too_large", "Message exceeds size limit");
  }

  let query = supabase.from("messages").select("*").eq("chat_id", chatId);
  query = byId != null
    ? query.eq("id", byId)
    : query.eq("sender_id", senderId).eq("client_message_id", byClientId);
  const { data: row, error: readErr } = await query.maybeSingle();
  if (readErr) {
    return errorResponse("database_error", readErr.message);
  }
  if (!row || hasMessageFlag(row.flags, MessageFlags.DELETED)) {
    return errorResponse("message_not_found", "No such message");
  }
  if (row.sender_id !== senderId) {
    return errorResponse("forbidden", "Only the sender edits a message");
  }
  // A resend of the edit applied last: the message as it stands.
  if (row.last_edit_id === editId) {
    return jsonResponse({ message: rowToMessageJson(row) });
  }

  const { data: edited, error } = await supabase
    .from("messages")
    .update({
      content,
      updated_at: new Date().toISOString(),
      flags: row.flags | MessageFlags.EDITED,
      last_edit_id: editId,
    })
    .eq("chat_id", chatId)
    .eq("id", row.id)
    .select("*")
    .single();
  if (error) {
    return errorResponse("database_error", error.message);
  }
  return jsonResponse({ message: rowToMessageJson(edited) });
}
