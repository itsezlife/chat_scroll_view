import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { MessageFlags, type MessageJson } from "./protocol.ts";
import { attachReactions } from "./reactions.ts";

const picture = {
  counts: [{ reaction: "unicode:1F44D", count: 2, chosen_order: null }],
  recent: [],
  can_see_list: true,
};

function message(id: number, flags = 0): MessageJson {
  return {
    id,
    chat_id: 1,
    sender_id: 1,
    created_at: 0,
    updated_at: 0,
    kind: 0,
    flags,
    reply_to_id: null,
    content: "",
    rich_content: null,
    extra: null,
  };
}

function caller(
  answer: { data?: unknown; error?: { code?: string; message: string } },
  calls: unknown[] = [],
): SupabaseClient {
  return {
    rpc(name: string, args: unknown) {
      calls.push([name, args]);
      return Promise.resolve({ data: null, error: null, ...answer });
    },
  } as unknown as SupabaseClient;
}

Deno.test("each message gets the caller's picture, or null without one", async () => {
  const calls: unknown[] = [];
  const messages = [message(5), message(6), message(7, MessageFlags.DELETED)];

  assertEquals(
    await attachReactions(
      caller({ data: { "5": picture } }, calls),
      1,
      messages,
    ),
    null,
  );

  assertEquals(messages.map((m) => m.reactions), [picture, null, undefined]);
  assertEquals(calls, [
    ["get_message_reactions", { p_chat_id: 1, p_message_ids: [5, 6] }],
  ]);
});

for (const code of ["28000", "42501", "PGRST301"]) {
  Deno.test(`a caller refused with ${code} gets the messages without them`, async () => {
    const messages = [message(5)];
    const refused = caller({ error: { code, message: "no" } });

    assertEquals(await attachReactions(refused, 1, messages), null);
    assertEquals("reactions" in messages[0], false);
  });
}

Deno.test("no session: the messages without them, nothing asked", async () => {
  const messages = [message(5)];

  assertEquals(await attachReactions(null, 1, messages), null);
  assertEquals("reactions" in messages[0], false);
});

Deno.test("any other failure is the function's", async () => {
  const error = { code: "57014", message: "timeout" };

  assertEquals(
    await attachReactions(caller({ error }), 1, [message(5)]),
    error,
  );
});
