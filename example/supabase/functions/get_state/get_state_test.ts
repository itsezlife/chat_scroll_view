import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { handleGetState } from "./handler.ts";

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

Deno.test("answers the caller's state", async () => {
  const calls: Rpc[] = [];
  const state = { user_id: 7, pts: 42, date: 1796630400 };
  const response = await handleGetState(
    mockSupabase({ data: state }, calls),
    {},
  );

  assertEquals(response.status, 200);
  assertEquals(await response.json(), state);
  assertEquals(calls, [{ name: "get_state", args: undefined }]);
});

Deno.test("a caller not joined is unauthorized", async () => {
  const response = await handleGetState(
    mockSupabase({ error: { code: "28000", message: "not_registered" } }),
    {},
  );
  const json = await response.json();

  assertEquals(response.status, 401);
  assertEquals(json.error.slug, "unauthorized");
});

Deno.test("a failing query is database_error", async () => {
  const response = await handleGetState(
    mockSupabase({ error: { code: "57014", message: "canceled" } }),
    {},
  );

  assertEquals((await response.json()).error.slug, "database_error");
});
