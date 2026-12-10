import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { callerClient, rpcErrorResponse } from "./user_rpc.ts";

for (
  const [code, slug, status] of [
    ["28000", "unauthorized", 401],
    ["PGRST301", "unauthorized", 401],
    ["PGRST303", "unauthorized", 401],
    ["22023", "malformed_frame", 400],
    ["42501", "forbidden", 403],
    ["40P01", "database_error", 500],
    [undefined, "database_error", 500],
  ] as const
) {
  Deno.test(`a failed call with code ${code} is ${slug}`, async () => {
    const response = rpcErrorResponse({ code, message: "boom" });
    const json = await response.json();
    assertEquals(response.status, status);
    assertEquals(json.error.slug, slug);
    assertEquals(json.error.message, "boom");
  });
}

Deno.test("no Authorization header: no caller client", () => {
  assertEquals(callerClient(new Request("http://x", { method: "POST" })), null);
});
