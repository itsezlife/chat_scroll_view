/**
 * load_dialogs Edge Function entrypoint.
 * POST only; delegates to handleLoadDialogs with a client acting as the caller.
 */

import { serveAsCaller } from "../_shared/user_rpc.ts";
import { handleLoadDialogs } from "./handler.ts";

serveAsCaller(handleLoadDialogs);
