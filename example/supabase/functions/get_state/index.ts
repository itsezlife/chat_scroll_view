/**
 * get_state Edge Function entrypoint.
 * POST only; delegates to handleGetState with a client acting as the caller.
 */

import { serveAsCaller } from "../_shared/user_rpc.ts";
import { handleGetState } from "./handler.ts";

serveAsCaller(handleGetState);
