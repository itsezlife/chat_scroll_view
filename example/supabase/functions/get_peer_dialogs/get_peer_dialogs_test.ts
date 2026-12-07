import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { handleGetPeerDialogs } from "./handler.ts";

interface Rpc {
  name: string;
  args?: Record<string, unknown>;
}

function mockSupabase(
  answer: { data?: unknown; error?: { code?: string; message: string } },
  calls: Rpc[] = [],
): SupabaseClient {
  return {
    rpc(name: string, args?: Record<string, unknown>) {
      calls.push({ name, args });
      return Promise.resolve({
        data: answer.data ?? null,
        error: answer.error ?? null,
      });
    },
  } as unknown as SupabaseClient;
}

async function answer(
  supabase: SupabaseClient,
  body: Record<string, unknown>,
) {
  const response = await handleGetPeerDialogs(supabase, body);
  return { status: response.status, json: await response.json() };
}

Deno.test("asks for the entries of the chats named", async () => {
  const calls: Rpc[] = [];
  const entries = {
    dialogs: [{ chat_id: 5, title: "E" }],
    state: { pts: 3, date: 1796630400 },
  };
  const { status, json } = await answer(
    mockSupabase({ data: entries }, calls),
    { chat_ids: [5, 77] },
  );

  assertEquals(status, 200);
  assertEquals(json, entries);
  assertEquals(calls, [{
    name: "get_peer_dialogs",
    args: { p_chat_ids: [5, 77] },
  }]);
});

Deno.test("rejects missing chat ids or ids that are not whole numbers", async () => {
  for (
    const body of [{}, { chat_ids: 5 }, { chat_ids: ["5"] }, {
      chat_ids: [1.5],
    }]
  ) {
    const calls: Rpc[] = [];
    const { status, json } = await answer(mockSupabase({}, calls), body);
    assertEquals(status, 400, JSON.stringify(body));
    assertEquals(json.error.slug, "malformed_frame");
    assertEquals(calls, []);
  }
});

Deno.test("an empty or too long list is malformed_frame (the server's range)", async () => {
  const { json } = await answer(
    mockSupabase({
      error: { code: "22023", message: "chat_ids must hold 1 to 100 ids" },
    }),
    { chat_ids: [] },
  );

  assertEquals(json.error.slug, "malformed_frame");
});

Deno.test("a caller not joined is unauthorized", async () => {
  const { json } = await answer(
    mockSupabase({ error: { code: "28000", message: "not_registered" } }),
    { chat_ids: [1] },
  );

  assertEquals(json.error.slug, "unauthorized");
});
