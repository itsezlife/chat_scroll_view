/**
 * The caller's own database session, for the account sync functions.
 *
 * Unlike the chat functions (service role, user id in the body), these act
 * as the signed-in user: the client is made with the anon key and the
 * caller's `Authorization` header, so the SQL functions find the user with
 * `auth.uid()` and row level security applies. A user id in a body would
 * let any caller read anyone's log.
 */

import {
  createClient,
  type SupabaseClient,
} from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { errorResponse, type ErrorSlug } from "./errors.ts";

/** A client acting as the caller, or null without an Authorization header. */
export function callerClient(req: Request): SupabaseClient | null {
  const authorization = req.headers.get("Authorization");
  if (!authorization) return null;
  return createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false },
    },
  );
}

/** The error a failed `rpc` call carries (PostgREST passes SQLSTATE codes). */
export interface RpcError {
  code?: string;
  message: string;
}

/**
 * The protocol error for a failed account sync call:
 *
 * | SQLSTATE / code         | Slug              | Raised when                      |
 * |-------------------------|-------------------|----------------------------------|
 * | 28000, PGRST301–PGRST303 | unauthorized     | not signed in, or not joined     |
 * | 22023                   | malformed_frame   | an argument out of range         |
 * | 42501                   | forbidden         | a chat the caller is not in      |
 * | anything else           | database_error    | transient: retry                 |
 */
export function rpcErrorResponse(error: RpcError): Response {
  const code = error.code ?? "";
  let slug: ErrorSlug = "database_error";
  if (code === "28000" || /^PGRST30[1-3]$/.test(code)) slug = "unauthorized";
  else if (code === "22023") slug = "malformed_frame";
  else if (code === "42501") slug = "forbidden";
  return errorResponse(slug, error.message);
}

/** A body field that must be a whole number when present. */
export function isOptionalInt(value: unknown): boolean {
  return value === undefined || value === null || Number.isInteger(value);
}

/** Serves a POST-only function whose handler acts as the caller. */
export function serveAsCaller<B>(
  handler: (supabase: SupabaseClient, body: B) => Promise<Response>,
) {
  Deno.serve(async (req) => {
    if (req.method === "OPTIONS") {
      return new Response(null, {
        headers: {
          "Access-Control-Allow-Origin": "*",
          "Access-Control-Allow-Headers": "authorization, content-type",
        },
      });
    }
    if (req.method !== "POST") {
      return errorResponse("malformed_frame", "POST required");
    }
    let body: unknown;
    try {
      const text = await req.text();
      body = text ? JSON.parse(text) : {};
    } catch {
      return errorResponse("malformed_frame", "Invalid JSON body");
    }
    if (typeof body !== "object" || body === null || Array.isArray(body)) {
      return errorResponse("malformed_frame", "Body must be a JSON object");
    }
    const supabase = callerClient(req);
    if (!supabase) {
      return errorResponse("unauthorized", "Authorization header required");
    }
    return handler(supabase, body as B);
  });
}
