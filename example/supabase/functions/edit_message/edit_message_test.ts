import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { handleEditMessage } from "./handler.ts";

type Row = Record<string, unknown>;

/** A messages table of [rows] that counts its updates. */
function mockSupabase(rows: Row[]) {
  const updates: Row[] = [];
  const from = (_table: string) => {
    const filters: [string, unknown][] = [];
    let patch: Row | null = null;
    const matching = () =>
      rows.filter((row) =>
        filters.every(([column, value]) => row[column] === value)
      );
    const builder = {
      select(_cols: string) {
        return builder;
      },
      eq(column: string, value: unknown) {
        filters.push([column, value]);
        return builder;
      },
      update(values: Row) {
        patch = values;
        return builder;
      },
      maybeSingle() {
        return Promise.resolve({ data: matching()[0] ?? null, error: null });
      },
      single() {
        const row = matching()[0];
        if (patch && row) {
          Object.assign(row, patch);
          updates.push({ ...patch });
        }
        return Promise.resolve({ data: row ?? null, error: null });
      },
    };
    return builder;
  };
  return { supabase: { from } as unknown as SupabaseClient, updates };
}

function message(overrides: Row = {}): Row {
  return {
    chat_id: 1,
    id: 7,
    sender_id: 1,
    created_at: "2026-12-01T09:00:00Z",
    updated_at: "2026-12-01T09:00:00Z",
    kind: 0,
    flags: 0,
    reply_to_id: null,
    content: "before",
    rich_content: null,
    extra: null,
    client_message_id: "cm1",
    last_edit_id: null,
    ...overrides,
  };
}

Deno.test("edit_message replaces the text, marks it edited and keeps the edit id", async () => {
  const { supabase, updates } = mockSupabase([message()]);
  const response = await handleEditMessage(supabase, {
    chat_id: 1,
    message_id: 7,
    content: "after",
    edit_id: "e1",
  });
  assertEquals(response.status, 200);
  const body = await response.json();
  assertEquals(body.message.content, "after");
  assertEquals(body.message.flags & 1, 1);
  assertEquals(updates.length, 1);
  assertEquals(updates[0].last_edit_id, "e1");
});

Deno.test("edit_message names a message by the client message id it was sent under", async () => {
  const { supabase } = mockSupabase([message()]);
  const response = await handleEditMessage(supabase, {
    chat_id: 1,
    client_message_id: "cm1",
    content: "after",
    edit_id: "e1",
  });
  assertEquals((await response.json()).message.content, "after");
});

Deno.test("edit_message answers a resend of the last edit without applying it again", async () => {
  const { supabase, updates } = mockSupabase([
    message({ content: "after", last_edit_id: "e1", flags: 1 }),
  ]);
  const response = await handleEditMessage(supabase, {
    chat_id: 1,
    message_id: 7,
    content: "after",
    edit_id: "e1",
  });
  assertEquals(response.status, 200);
  assertEquals((await response.json()).message.content, "after");
  assertEquals(updates.length, 0);
});

Deno.test("edit_message refuses another sender's message, a missing or deleted one", async () => {
  for (
    const [rows, slug] of [
      [[message({ sender_id: 2 })], "forbidden"],
      [[], "message_not_found"],
      [[message({ flags: 2 })], "message_not_found"],
    ] as [Row[], string][]
  ) {
    const { supabase } = mockSupabase(rows);
    const response = await handleEditMessage(supabase, {
      chat_id: 1,
      message_id: 7,
      content: "after",
      edit_id: "e1",
    });
    assertEquals((await response.json()).error.slug, slug);
  }
});

Deno.test("edit_message refuses a malformed request", async () => {
  const { supabase } = mockSupabase([message()]);
  for (
    const request of [
      { chat_id: 1, message_id: 7, content: "after" },
      { chat_id: 1, message_id: 7, content: "after", edit_id: "x".repeat(65) },
      { chat_id: 1, content: "after", edit_id: "e1" },
      { chat_id: 1, message_id: 7, client_message_id: "cm1", content: "a", edit_id: "e1" },
      { chat_id: 1, message_id: 7, content: "  ", edit_id: "e1" },
    ]
  ) {
    const response = await handleEditMessage(supabase, request);
    assertEquals(response.status, 400);
    assertEquals((await response.json()).error.slug, "malformed_frame");
  }
});
