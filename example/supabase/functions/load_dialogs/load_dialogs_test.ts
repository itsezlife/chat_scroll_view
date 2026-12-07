import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { handleLoadDialogs } from "./handler.ts";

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

function dialog(chatId: number, pinnedRank: number | null = null) {
  return {
    chat_id: chatId,
    kind: 1,
    parent_id: null,
    title: `Chat ${chatId}`,
    avatar_url: null,
    member_count: 2,
    top_message: {
      id: 4,
      sender_id: 2,
      created_at: 1796630400,
      kind: 0,
      flags: 0,
      content_preview: "hi",
    },
    unread_count: 1,
    unread_mentions: 0,
    read_inbox_max_id: 3,
    read_outbox_max_id: 4,
    marked_unread: false,
    pinned_rank: pinnedRank,
    folder: 0,
    muted_until: null,
    draft: null,
    order_date: 1796630400,
  };
}

async function answer(
  supabase: SupabaseClient,
  body: Record<string, unknown>,
) {
  const response = await handleLoadDialogs(supabase, body);
  return { status: response.status, json: await response.json() };
}

Deno.test("the first page: no offset, the server's default limit", async () => {
  const calls: Rpc[] = [];
  const page = {
    dialogs: [dialog(4, 1), dialog(9)],
    next_offset: { date: 1796630400, chat_id: 9 },
    state: { pts: 12, date: 1796630400 },
  };
  const { status, json } = await answer(
    mockSupabase({ data: page }, calls),
    {},
  );

  assertEquals(status, 200);
  assertEquals(json, page);
  assertEquals(calls, [{
    name: "load_dialogs",
    args: {
      p_limit: undefined,
      p_offset_date: undefined,
      p_offset_chat_id: undefined,
    },
  }]);
});

Deno.test("a next page passes the previous next_offset", async () => {
  const calls: Rpc[] = [];
  await answer(
    mockSupabase({
      data: { dialogs: [], next_offset: null, state: { pts: 1, date: 1 } },
    }, calls),
    { limit: 20, offset: { date: 1796630400, chat_id: 9 } },
  );

  assertEquals(calls[0].args, {
    p_limit: 20,
    p_offset_date: 1796630400,
    p_offset_chat_id: 9,
  });
});

Deno.test("rejects a fractional limit or an incomplete offset", async () => {
  for (
    const body of [
      { limit: 1.5 },
      { offset: { date: 1 } },
      { offset: { chat_id: 1 } },
      { offset: "1:2" },
    ]
  ) {
    const calls: Rpc[] = [];
    const { status, json } = await answer(mockSupabase({}, calls), body);
    assertEquals(status, 400, JSON.stringify(body));
    assertEquals(json.error.slug, "malformed_frame");
    assertEquals(calls, []);
  }
});

Deno.test("a limit the server refuses is malformed_frame", async () => {
  const { json } = await answer(
    mockSupabase({
      error: { code: "22023", message: "limit must be 1 to 500" },
    }),
    { limit: 501 },
  );

  assertEquals(json.error.slug, "malformed_frame");
});

Deno.test("a caller not joined is unauthorized", async () => {
  const { status, json } = await answer(
    mockSupabase({ error: { code: "28000", message: "not_registered" } }),
    {},
  );

  assertEquals(status, 401);
  assertEquals(json.error.slug, "unauthorized");
});
