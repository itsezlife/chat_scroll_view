/**
 * get_difference Edge Function entrypoint.
 * POST only; delegates to handleGetDifference with a client acting as the caller.
 */

import { serveAsCaller } from "../_shared/user_rpc.ts";
import { handleGetDifference } from "./handler.ts";

serveAsCaller(handleGetDifference);
