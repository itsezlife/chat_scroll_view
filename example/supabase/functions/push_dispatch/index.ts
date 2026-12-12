/**
 * push_dispatch Edge Function entrypoint.
 *
 * POST with `Authorization: Bearer <PUSH_DISPATCH_SECRET>` (deploy with
 * verify_jwt off: pg_net calls it with the shared secret, not a user's
 * token). Secrets: FCM_PROJECT_ID, FCM_SERVICE_ACCOUNT (the service
 * account's JSON), PUSH_DISPATCH_SECRET; SUPABASE_URL and
 * SUPABASE_SERVICE_ROLE_KEY are set by the platform.
 */

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { errorResponse, jsonResponse } from "../_shared/errors.ts";
import type { ServiceAccount } from "./fcm.ts";
import { AccessTokens, send } from "./fcm.ts";
import type { ClaimedPush, PushQueue } from "./handler.ts";
import { authorized, drain } from "./handler.ts";

function queueOf(supabase: SupabaseClient): PushQueue {
  const call = async <T>(
    fn: string,
    args: Record<string, unknown>,
  ): Promise<T> => {
    const { data, error } = await supabase.rpc(fn, args);
    if (error) throw new Error(`${fn}: ${error.message}`);
    return data as T;
  };
  return {
    claim: (limit) => call<ClaimedPush[]>("push_claim", { p_limit: limit }),
    done: (ids) => call("push_done", { p_ids: ids }),
    retry: (ids, after) =>
      call("push_retry", { p_ids: ids, p_after_seconds: after }),
    dropDevices: (ids) => call("push_drop_devices", { p_device_ids: ids }),
  };
}

let tokens: AccessTokens | null = null;

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return errorResponse("malformed_frame", "POST required");
  }
  if (
    !authorized(
      req.headers.get("Authorization"),
      Deno.env.get("PUSH_DISPATCH_SECRET") ?? "",
    )
  ) {
    return errorResponse("unauthorized", "Wrong or missing dispatch secret");
  }
  await req.body?.cancel();

  const projectId = Deno.env.get("FCM_PROJECT_ID");
  const accountJson = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!projectId || !accountJson) {
    return errorResponse(
      "internal_error",
      "FCM_PROJECT_ID or FCM_SERVICE_ACCOUNT is not set",
    );
  }
  if (tokens == null) {
    tokens = new AccessTokens(JSON.parse(accountJson) as ServiceAccount);
  }
  const accessTokens = tokens;

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );
  try {
    const result = await drain(
      queueOf(supabase),
      (message) => send(projectId, accessTokens, message),
    );
    return jsonResponse(result);
  } catch (error) {
    console.error(`push_dispatch: ${error}`);
    return errorResponse("internal_error", `${error}`);
  }
});
