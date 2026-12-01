/**
 * send_message handler — INSERT plain-text Message and return MessageJson.
 *
 * POST body: `{ chat_id, content, sender_id?, client_message_id? }` (sender_id defaults to 1).
 * Inserts messages with kind=0 (Text), flags=0; chat_last_message trigger maintains tail.
 * Response: `{ message: MessageJson }`.
 *
 * Idempotent per `client_message_id` (1–64 characters): a send whose
 * (chat_id, sender_id, client_message_id) is stored already answers that
 * message and stores nothing, so a client may resend after a lost answer.
 * The unique index `messages_client_message_id_key` settles a race of two
 * attempts: the loser reads the winner's row.
 * Errors: malformed_frame, message_too_large, chat_not_found, database_error.
 */

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { errorResponse, jsonResponse } from "../_shared/errors.ts";
import { MessageKind, rowToMessageJson } from "../_shared/protocol.ts";

export interface SendRequest {
  chat_id?: number;
  content?: string;
  sender_id?: number;
  client_message_id?: string;
}

const MAX_CONTENT_LENGTH = 32_000;
const MAX_CLIENT_MESSAGE_ID_LENGTH = 64;

/** Postgres unique_violation. */
const UNIQUE_VIOLATION = "23505";

/** The message (chat, sender) stored under [clientMessageId], if any. */
async function storedSend(
  supabase: SupabaseClient,
  chatId: number,
  senderId: number,
  clientMessageId: string,
) {
  return await supabase
    .from("messages")
    .select("*")
    .eq("chat_id", chatId)
    .eq("sender_id", senderId)
    .eq("client_message_id", clientMessageId)
    .maybeSingle();
}

export async function handleSendMessage(
  supabase: SupabaseClient,
  body: SendRequest,
): Promise<Response> {
  const chatId = body.chat_id;
  const content = body.content?.trim() ?? "";
  const senderId = body.sender_id ?? 1;
  const clientMessageId = body.client_message_id;

  if (chatId == null || !Number.isInteger(chatId)) {
    return errorResponse("malformed_frame", "chat_id required");
  }
  if (!content) {
    return errorResponse("malformed_frame", "content required");
  }
  if (
    clientMessageId != null &&
    (typeof clientMessageId !== "string" || clientMessageId.length < 1 ||
      clientMessageId.length > MAX_CLIENT_MESSAGE_ID_LENGTH)
  ) {
    return errorResponse("malformed_frame", "client_message_id must be 1-64 characters");
  }
  if (content.length > MAX_CONTENT_LENGTH) {
    return errorResponse("message_too_large", "Message exceeds size limit");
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

  if (clientMessageId) {
    const { data: stored, error: storedErr } = await storedSend(
      supabase,
      chatId,
      senderId,
      clientMessageId,
    );
    if (storedErr) {
      return errorResponse("database_error", storedErr.message);
    }
    if (stored) {
      return jsonResponse({ message: rowToMessageJson(stored) });
    }
  }

  const { data: maxRow } = await supabase
    .from("messages")
    .select("id")
    .eq("chat_id", chatId)
    .order("id", { ascending: false })
    .limit(1)
    .maybeSingle();

  const nextId = (maxRow?.id ?? 0) + 1;
  const now = new Date().toISOString();

  const { data: inserted, error } = await supabase
    .from("messages")
    .insert({
      chat_id: chatId,
      id: nextId,
      sender_id: senderId,
      created_at: now,
      updated_at: now,
      kind: MessageKind.Text,
      flags: 0,
      content,
      client_message_id: clientMessageId ?? null,
    })
    .select("*")
    .single();

  if (error) {
    // Another attempt of the same send stored it first: answer that one.
    if (error.code === UNIQUE_VIOLATION && clientMessageId) {
      const { data: stored } = await storedSend(
        supabase,
        chatId,
        senderId,
        clientMessageId,
      );
      if (stored) return jsonResponse({ message: rowToMessageJson(stored) });
    }
    return errorResponse("database_error", error.message);
  }

  return jsonResponse({ message: rowToMessageJson(inserted) });
}
