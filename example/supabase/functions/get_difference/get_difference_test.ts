import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { handleGetDifference } from "./handler.ts";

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

function update(pts: number) {
  return {
    pts,
    pts_count: 1,
    kind: "new_message",
    chat_id: 3,
    message_id: 40 + pts,
    payload: { message: { id: 40 + pts }, mentions_me: false },
    at: "2026-12-07T10:00:00.123456+00:00",
  };
}

async function answer(
  supabase: SupabaseClient,
  body: Record<string, unknown>,
) {
  const response = await handleGetDifference(supabase, body);
  return { status: response.status, json: await response.json() };
}

Deno.test("asks for the updates after pts, defaults left to the server", async () => {
  const calls: Rpc[] = [];
  const difference = {
    updates: [update(8), update(9)],
    state: { pts: 9, date: 1796630400 },
    slice: false,
    too_long: false,
  };
  const { status, json } = await answer(
    mockSupabase({ data: difference }, calls),
    { pts: 7 },
  );

  assertEquals(status, 200);
  assertEquals(json, difference);
  assertEquals(calls, [{
    name: "get_difference",
    args: { p_pts: 7, p_limit: undefined, p_total_limit: undefined },
  }]);
});

Deno.test("passes the slice limit and the total limit", async () => {
  const calls: Rpc[] = [];
  await answer(
    mockSupabase({
      data: {
        updates: [],
        state: { pts: 0, date: 1 },
        slice: false,
        too_long: false,
      },
    }, calls),
    { pts: 0, limit: 50, total_limit: 5000 },
  );

  assertEquals(calls[0].args, { p_pts: 0, p_limit: 50, p_total_limit: 5000 });
});

Deno.test("a slice and too long come back as the server answered them", async () => {
  for (
    const difference of [
      {
        updates: [update(1)],
        state: { pts: 1, date: 1 },
        slice: true,
        too_long: false,
      },
      {
        updates: [],
        state: { pts: 900, date: 1 },
        slice: false,
        too_long: true,
      },
    ]
  ) {
    const { json } = await answer(mockSupabase({ data: difference }), {
      pts: 0,
    });
    assertEquals(json, difference);
  }
});

Deno.test("rejects a missing or fractional pts and non-integer limits", async () => {
  for (
    const body of [
      {},
      { pts: "3" },
      { pts: 1.5 },
      { pts: 1, limit: "10" },
      { pts: 1, total_limit: 2.5 },
    ]
  ) {
    const calls: Rpc[] = [];
    const { status, json } = await answer(mockSupabase({}, calls), body);
    assertEquals(status, 400, JSON.stringify(body));
    assertEquals(json.error.slug, "malformed_frame");
    assertEquals(calls, []);
  }
});

Deno.test("an argument the server refuses is malformed_frame", async () => {
  const { status, json } = await answer(
    mockSupabase({
      error: { code: "22023", message: "limit must be 1 to 1000" },
    }),
    { pts: 0, limit: 5000 },
  );

  assertEquals(status, 400);
  assertEquals(json.error.slug, "malformed_frame");
});

Deno.test("a caller not joined is unauthorized", async () => {
  const { json } = await answer(
    mockSupabase({ error: { code: "28000", message: "not_registered" } }),
    { pts: 0 },
  );

  assertEquals(json.error.slug, "unauthorized");
});
