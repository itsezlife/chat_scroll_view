/**
 * Reactions on the messages a function answers.
 *
 * A message's reactions differ per user (which are theirs, which they have
 * not seen), so they are read as the caller, never with the service role:
 * the `get_message_reactions` RPC of migration
 * 20261224000000_message_reactions.sql, which finds the user with
 * `auth.uid()`.
 */

import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { hasMessageFlag, MessageFlags } from "./protocol_enums.ts";
import type { MessageJson, MessageReactionsJson } from "./protocol.ts";
import type { RpcError } from "./user_rpc.ts";

/** The most messages one `get_message_reactions` call takes. */
const MAX_IDS = 1000;

/**
 * Puts the caller's `reactions` on each of `messages` of `chatId`: the
 * picture, or null for a message without any. Answers the error when they
 * could not be read; the function then fails rather than send messages a
 * client would keep without their reactions.
 *
 * A caller who has none to read (no session, not joined, not in the chat)
 * is not an error: the messages go out without the field.
 */
export async function attachReactions(
  caller: SupabaseClient | null,
  chatId: number,
  messages: MessageJson[],
): Promise<RpcError | null> {
  const shown = messages.filter((m) =>
    !hasMessageFlag(m.flags, MessageFlags.DELETED)
  );
  if (!caller || !shown.length) return null;
  const pictures: Record<string, MessageReactionsJson> = {};
  for (let i = 0; i < shown.length; i += MAX_IDS) {
    const { data, error } = await caller.rpc("get_message_reactions", {
      p_chat_id: chatId,
      p_message_ids: shown.slice(i, i + MAX_IDS).map((m) => m.id),
    });
    if (error) return isNoReader(error) ? null : error;
    Object.assign(pictures, data ?? {});
  }
  for (const message of shown) {
    message.reactions = pictures[String(message.id)] ?? null;
  }
  return null;
}

/**
 * Not signed in or not joined, or not a member of the chat: there is nothing
 * of the caller's own to read about its messages.
 */
export function isNoReader(error: RpcError): boolean {
  const code = error.code ?? "";
  return code === "28000" || code === "42501" || /^PGRST30[1-3]$/.test(code);
}
