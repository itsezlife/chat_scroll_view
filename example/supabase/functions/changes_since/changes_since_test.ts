import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { handleChangesSince, MAX_CHANGES } from "./handler.ts";

interface Rpc {
  name: string;
  args?: Record<string, unknown>;
}

function row(id: number, flags = 0, content = `message ${id}`) {
  return {
    chat_id: 1,
    id,
    sender_id: 1,
    created_at: "2026-12-01T10:00:00.000000+00:00",
    updated_at: "2026-12-01T10:05:00.000000+00:00",
    kind: 0,
    flags,
    reply_to_id: null,
    content,
    rich_content: null,
    extra: null,
    client_message_id: null,
    last_edit_id: null,
    changed_at: "2026-12-01T10:05:00.123456+00:00",
  };
}

function mockSupabase(options: {
  chatCount?: number;
  changes?: unknown[];
  head?: string;
  horizonUs?: number;
  failRpc?: string;
  calls?: Rpc[];
}): SupabaseClient {
  const calls = options.calls ?? [];
  return {
    from(_table: string) {
      const builder = {
        select(_cols: string, _opts?: unknown) {
          return builder;
        },
        eq(_column: string, _value: unknown) {
          return builder;
        },
        then(resolve: (value: { count: number; error: null }) => void) {
          resolve({ count: options.chatCount ?? 1, error: null });
        },
      };
      return builder;
    },
    rpc(name: string, args?: Record<string, unknown>) {
      calls.push({ name, args });
      if (options.failRpc === name) {
        return Promise.resolve({ data: null, error: { message: "boom" } });
      }
      const data = name === "message_changes_since"
        ? options.changes ?? []
        : name === "message_changes_head"
        ? options.head ?? "0:0"
        : options.horizonUs ?? 0;
      return Promise.resolve({ data, error: null });
    },
  } as unknown as SupabaseClient;
}

async function answer(
  supabase: SupabaseClient,
  body: Record<string, unknown>,
) {
  const response = await handleChangesSince(supabase, body);
  return { status: response.status, json: await response.json() };
}

Deno.test("lists edits, sends and deletes since the cursor, oldest first", async () => {
  const calls: Rpc[] = [];
  const { status, json } = await answer(
    mockSupabase({
      calls,
      changes: [
        {
          id: 5,
          deleted: false,
          message: row(5, 1, "edited"),
          cursor: "100:5",
        },
        { id: 6, deleted: true, message: null, cursor: "200:6" },
        { id: 7, deleted: false, message: row(7), cursor: "300:7" },
      ],
    }),
    { chat_id: 1, cursor: "50:4" },
  );

  assertEquals(status, 200);
  assertEquals(json.too_far, false);
  assertEquals(json.cursor, "300:7");
  assertEquals(
    json.changes.map((
      c: { id: number; deleted: boolean },
    ) => [c.id, c.deleted]),
    [[5, false], [6, true], [7, false]],
  );
  assertEquals(json.changes[0].message.content, "edited");
  assertEquals(json.changes[0].message.updated_at, 1796119500);
  assertEquals("last_edit_id" in json.changes[0].message, false);
  assertEquals(calls.at(-1), {
    name: "message_changes_since",
    args: {
      p_chat_id: 1,
      p_since_us: 50,
      p_since_id: 4,
      p_limit: MAX_CHANGES + 1,
    },
  });
});

Deno.test("a row flagged DELETED is a delete, its text never sent", async () => {
  const { json } = await answer(
    mockSupabase({
      changes: [{
        id: 5,
        deleted: true,
        message: row(5, 2, "secret"),
        cursor: "1:5",
      }],
    }),
    { chat_id: 1, cursor: "0:0" },
  );

  assertEquals(json.changes, [{ id: 5, deleted: true }]);
});

Deno.test("a signed-in caller gets each message's reactions, and whether it is opened", async () => {
  const picture = {
    counts: [{ reaction: "unicode:1F44D", count: 1, chosen_order: 0 }],
    recent: [],
    can_see_list: true,
  };
  const caller = {
    rpc: (name: string) =>
      Promise.resolve({
        data: name === "get_opened_content" ? [7] : { "5": picture },
        error: null,
      }),
  } as unknown as SupabaseClient;
  const response = await handleChangesSince(
    mockSupabase({
      changes: [
        { id: 5, deleted: false, message: row(5), cursor: "1:5" },
        { id: 6, deleted: true, message: null, cursor: "2:6" },
        { id: 7, deleted: false, message: row(7), cursor: "3:7" },
      ],
    }),
    { chat_id: 1, cursor: "0:0" },
    caller,
  );
  const { changes } = await response.json();

  assertEquals(changes[0].message.reactions, picture);
  assertEquals(changes[1], { id: 6, deleted: true });
  assertEquals(changes[2].message.reactions, null);
  assertEquals(changes[0].message.content_opened, false);
  assertEquals(changes[2].message.content_opened, true);
});

Deno.test("only a message's latest change is listed", async () => {
  const { json } = await answer(
    mockSupabase({
      changes: [
        { id: 6, deleted: true, message: null, cursor: "1:6" },
        { id: 5, deleted: false, message: row(5), cursor: "2:5" },
        { id: 6, deleted: false, message: row(6, 0, "again"), cursor: "3:6" },
      ],
    }),
    { chat_id: 1, cursor: "0:0" },
  );

  assertEquals(json.changes.map((c: { id: number }) => c.id), [5, 6]);
  assertEquals(json.changes[1].message.content, "again");
});

Deno.test("nothing changed: no changes and the same cursor", async () => {
  const { json } = await answer(mockSupabase({}), {
    chat_id: 1,
    cursor: "9:3",
  });

  assertEquals(json, { changes: [], cursor: "9:3", too_far: false });
});

Deno.test("too far without a cursor: the chat's present one", async () => {
  const calls: Rpc[] = [];
  const { json } = await answer(mockSupabase({ calls, head: "77:9" }), {
    chat_id: 1,
  });

  assertEquals(json, { changes: [], cursor: "77:9", too_far: true });
  assertEquals(calls.map((c) => c.name), ["message_changes_head"]);
});

Deno.test("too far from before the purge horizon", async () => {
  const { json } = await answer(
    mockSupabase({ horizonUs: 1000, head: "2000:4" }),
    { chat_id: 1, cursor: "999:12" },
  );

  assertEquals(json, { changes: [], cursor: "2000:4", too_far: true });
});

Deno.test("too far when more than the most one answer lists changed", async () => {
  const changes = Array.from({ length: MAX_CHANGES + 1 }, (_, i) => ({
    id: i + 1,
    deleted: true,
    message: null,
    cursor: `${i + 1}:${i + 1}`,
  }));
  const { json } = await answer(mockSupabase({ changes, head: "h:1" }), {
    chat_id: 1,
    cursor: "0:0",
  });

  assertEquals(json.too_far, true);
  assertEquals(json.changes, []);
});

Deno.test("rejects a missing chat id or a malformed cursor", async () => {
  for (
    const body of [{}, { chat_id: "1" }, { chat_id: 1, cursor: "x" }, {
      chat_id: 1,
      cursor: "1:2:3",
    }, { chat_id: 1, cursor: 5 }]
  ) {
    const { status, json } = await answer(mockSupabase({}), body);
    assertEquals(status, 400, JSON.stringify(body));
    assertEquals(json.error.slug, "malformed_frame");
  }
});

Deno.test("an unknown chat is chat_not_found", async () => {
  const { json } = await answer(mockSupabase({ chatCount: 0 }), {
    chat_id: 9,
    cursor: "1:1",
  });

  assertEquals(json.error.slug, "chat_not_found");
});

Deno.test("a failing query is database_error", async () => {
  for (
    const failRpc of [
      "message_changes_since",
      "message_changes_horizon_us",
      "message_changes_head",
    ]
  ) {
    const { json } = await answer(mockSupabase({ failRpc }), {
      chat_id: 1,
      cursor: failRpc === "message_changes_head" ? undefined : "1:1",
    });
    assertEquals(json.error.slug, "database_error", failRpc);
  }
});
