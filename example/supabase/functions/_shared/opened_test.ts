import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { MessageFlags, type MessageJson } from "./protocol.ts";
import { attachOpened } from "./opened.ts";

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

Deno.test("each message says whether it is opened, a deleted one nothing", async () => {
  const calls: unknown[] = [];
  const messages = [message(5), message(6), message(7, MessageFlags.DELETED)];

  assertEquals(
    await attachOpened(
      caller({ data: [5] }, calls),
      1,
      messages,
    ),
    null,
  );

  assertEquals(messages.map((m) => m.content_opened), [true, false, undefined]);
  assertEquals(calls, [
    ["get_opened_content", { p_chat_id: 1, p_message_ids: [5, 6] }],
  ]);
});

for (const code of ["28000", "42501", "PGRST301"]) {
  Deno.test(`a caller refused with ${code} gets the messages without them`, async () => {
    const messages = [message(5)];
    const refused = caller({ error: { code, message: "no" } });

    assertEquals(await attachOpened(refused, 1, messages), null);
    assertEquals("content_opened" in messages[0], false);
  });
}

Deno.test("no session: the messages without them, nothing asked", async () => {
  const messages = [message(5)];

  assertEquals(await attachOpened(null, 1, messages), null);
  assertEquals("content_opened" in messages[0], false);
});

Deno.test("any other failure is the function's", async () => {
  const error = { code: "57014", message: "timeout" };

  assertEquals(
    await attachOpened(caller({ error }), 1, [message(5)]),
    error,
  );
});
