/**
 * Whether the content of the messages a function answers was opened.
 *
 * It differs per user (what they opened, or what anybody opened of theirs),
 * so it is read as the caller, as the reactions are: the `get_opened_content`
 * RPC of migration 20261227000000_content_opened.sql.
 */

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { hasMessageFlag, MessageFlags } from "./protocol_enums.ts";
import type { MessageJson } from "./protocol.ts";
import { isNoReader } from "./reactions.ts";
import type { RpcError } from "./user_rpc.ts";

/** The most messages one `get_opened_content` call takes. */
const MAX_IDS = 1000;

/**
 * Puts the caller's `content_opened` on each of `messages` of `chatId`.
 * Answers the error when it could not be read; the function then fails
 * rather than send messages a client would keep as never opened.
 *
 * A caller who has none to read is not an error, as in attachReactions: the
 * messages go out without the field.
 */
export async function attachOpened(
  caller: SupabaseClient | null,
  chatId: number,
  messages: MessageJson[],
): Promise<RpcError | null> {
  const shown = messages.filter((m) =>
    !hasMessageFlag(m.flags, MessageFlags.DELETED)
  );
  if (!caller || !shown.length) return null;
  const opened = new Set<number>();
  for (let i = 0; i < shown.length; i += MAX_IDS) {
    const { data, error } = await caller.rpc("get_opened_content", {
      p_chat_id: chatId,
      p_message_ids: shown.slice(i, i + MAX_IDS).map((m) => m.id),
    });
    if (error) return isNoReader(error) ? null : error;
    for (const id of (data ?? []) as number[]) opened.add(id);
  }
  for (const message of shown) {
    message.content_opened = opened.has(message.id);
  }
  return null;
}
