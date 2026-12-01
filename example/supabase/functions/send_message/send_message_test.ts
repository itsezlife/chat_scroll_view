import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { handleSendMessage } from "./handler.ts";

function mockSupabase(
  newestId: number,
  chatCount = 1,
  stored: Map<string, Record<string, unknown>> = new Map(),
): SupabaseClient {
  let inserted: Record<string, unknown> | null = null;

  const from = (table: string) => {
    const state = {
      head: false,
      orderDesc: false,
      clientMessageId: null as string | null,
    };

    const builder = {
      select(_cols: string, opts?: { count?: string; head?: boolean }) {
        state.head = opts?.head === true;
        return builder;
      },
      eq(column: string, value: unknown) {
        if (column === "client_message_id") {
          state.clientMessageId = value as string;
        }
        return builder;
      },
      order(_column: string, opts?: { ascending?: boolean }) {
        state.orderDesc = opts?.ascending === false;
        return builder;
      },
      limit(_n: number) {
        return builder;
      },
      maybeSingle() {
        if (table === "messages" && state.clientMessageId != null) {
          return Promise.resolve({
            data: stored.get(state.clientMessageId) ?? null,
            error: null,
          });
        }
        if (table === "messages") {
          return Promise.resolve({
            data: newestId > 0 ? { id: newestId } : null,
            error: null,
          });
        }
        return Promise.resolve({ data: null, error: null });
      },
      insert(payload: Record<string, unknown>) {
        inserted = { ...payload };
        const id = payload.client_message_id;
        if (typeof id === "string") stored.set(id, inserted);
        return {
          select(_cols: string) {
            return {
              single() {
                return Promise.resolve({
                  data: inserted,
                  error: null,
                });
              },
            };
          },
        };
      },
      then(resolve: (value: { count: number | null; error: null }) => void) {
        if (state.head && table === "chats") {
          resolve({ count: chatCount, error: null });
          return;
        }
        resolve({ count: 0, error: null });
      },
    };

    return builder;
  };

  return { from } as unknown as SupabaseClient;
}

Deno.test("send_message assigns sequential id and returns message shape", async () => {
  const supabase = mockSupabase(10004);

  const response = await handleSendMessage(supabase, {
    chat_id: 1,
    content: "hello",
    sender_id: 1,
  });

  assertEquals(response.status, 200);
  const body = await response.json();
  assertEquals(body.message.id, 10005);
  assertEquals(body.message.chat_id, 1);
  assertEquals(body.message.content, "hello");
  assertEquals(typeof body.message.created_at, "number");
});

Deno.test("send_message rejects empty content", async () => {
  const response = await handleSendMessage(mockSupabase(1), {
    chat_id: 1,
    content: "   ",
  });
  assertEquals(response.status, 400);
  const body = await response.json();
  assertEquals(body.error.slug, "malformed_frame");
});

Deno.test("send_message stores a client message id once and answers a resend with the stored message", async () => {
  const stored = new Map<string, Record<string, unknown>>();

  const first = await handleSendMessage(mockSupabase(10004, 1, stored), {
    chat_id: 1,
    content: "hello",
    client_message_id: "cm1",
  });
  const again = await handleSendMessage(mockSupabase(10005, 1, stored), {
    chat_id: 1,
    content: "hello",
    client_message_id: "cm1",
  });

  const firstBody = await first.json();
  const againBody = await again.json();
  assertEquals(firstBody.message.id, 10005);
  assertEquals(firstBody.message.client_message_id, "cm1");
  assertEquals(againBody.message.id, 10005, "the stored message, not a second copy");
  assertEquals(stored.size, 1);
});

Deno.test("send_message rejects a client message id over 64 characters", async () => {
  const response = await handleSendMessage(mockSupabase(1), {
    chat_id: 1,
    content: "hello",
    client_message_id: "x".repeat(65),
  });
  assertEquals(response.status, 400);
  const body = await response.json();
  assertEquals(body.error.slug, "malformed_frame");
});
