/**
 * get_peer_dialogs Edge Function entrypoint.
 * POST only; delegates to handleGetPeerDialogs with a client acting as the caller.
 */

import { serveAsCaller } from "../_shared/user_rpc.ts";
import { handleGetPeerDialogs } from "./handler.ts";

serveAsCaller(handleGetPeerDialogs);
