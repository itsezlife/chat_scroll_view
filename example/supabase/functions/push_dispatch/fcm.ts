/**
 * FCM HTTP v1: the request a push becomes, the OAuth token it is sent
 * with, and what each answer means for the queue row.
 *
 * Android gets a data message (the app draws the notification, from the
 * background too): high priority for a message, normal for a clear.
 * iOS gets, through FCM's `apns` block, an alert with `mutable-content`
 * (the notification service extension decrypts the notice and replaces the
 * text; the alert's own text is the fallback "New message"), the chat as
 * `thread-id` and a category per chat kind; a clear is a background push
 * (`content-available`). Both carry the wire in `data`.
 */

import type { Notice, Wire } from "./notice.ts";
import { decodeBase64, encodeBase64 } from "./notice.ts";

export type Platform = "android" | "ios";

export type FcmMessage = {
  message: {
    token: string;
    data: Wire;
    android?: { priority: "HIGH" | "NORMAL"; ttl: string };
    apns?: {
      headers: Record<string, string>;
      payload: { aps: Record<string, unknown> };
    };
  };
};

/** The iOS notification category of a chat kind: reply in direct chats and groups. */
export function apnsCategory(chatKind: number): string {
  switch (chatKind) {
    case 0:
      return "r";
    case 1:
      return "gr";
    default:
      return "c";
  }
}

const fallbackTexts: Record<string, string> = {
  en: "New message",
  ru: "Новое сообщение",
};

/** The alert text iOS shows when the extension cannot decrypt in time. */
export function fallbackText(locale: string | null | undefined): string {
  const language = (locale ?? "en").toLowerCase().split(/[-_]/)[0];
  return fallbackTexts[language] ?? fallbackTexts.en;
}

/** The FCM v1 request body for one push to one device. */
export function buildMessage(
  device: { platform: Platform; token: string; locale?: string | null },
  notice: Notice,
  wire: Wire,
): FcmMessage {
  const ttlSeconds = 86400;
  if (device.platform === "android") {
    return {
      message: {
        token: device.token,
        data: wire,
        android: {
          priority: notice.k === "msg" ? "HIGH" : "NORMAL",
          ttl: `${ttlSeconds}s`,
        },
      },
    };
  }
  if (notice.k !== "msg") {
    return {
      message: {
        token: device.token,
        data: wire,
        apns: {
          headers: { "apns-push-type": "background", "apns-priority": "5" },
          payload: { aps: { "content-available": 1 } },
        },
      },
    };
  }
  const aps: Record<string, unknown> = {
    alert: { body: fallbackText(device.locale) },
    "mutable-content": 1,
    "thread-id": String(notice.chat),
    category: apnsCategory(notice.chat_kind),
  };
  if (!notice.silent) aps.sound = "default";
  return {
    message: {
      token: device.token,
      data: wire,
      apns: {
        headers: {
          "apns-push-type": "alert",
          "apns-priority": "10",
          "apns-expiration": String(Math.floor(Date.now() / 1000) + ttlSeconds),
        },
        payload: { aps },
      },
    },
  };
}

/** What a send's answer means for the row. */
export type SendOutcome =
  | { kind: "sent" }
  /** The token is dead: drop the device (and so its rows). */
  | { kind: "dead_device" }
  /** Can never go (a request FCM refuses): drop the row. */
  | { kind: "rejected"; reason: string }
  /** Try again later; [afterSeconds] when FCM said how long. */
  | { kind: "retry"; afterSeconds: number | null; reason: string };

type FcmErrorBody = {
  error?: {
    code?: number;
    status?: string;
    message?: string;
    details?: Array<{ "@type"?: string; errorCode?: string }>;
  };
};

function fcmErrorCode(body: FcmErrorBody): string | undefined {
  for (const d of body.error?.details ?? []) {
    if (d.errorCode) return d.errorCode;
  }
  return body.error?.status;
}

function retryAfterSeconds(response: Response): number | null {
  const header = response.headers.get("retry-after");
  if (header == null) return null;
  const seconds = Number(header);
  if (Number.isFinite(seconds)) return Math.max(0, Math.ceil(seconds));
  const at = Date.parse(header);
  return Number.isNaN(at)
    ? null
    : Math.max(0, Math.ceil((at - Date.now()) / 1000));
}

/** Reads an FCM answer: 200 sent; UNREGISTERED / 404 / SENDER_ID_MISMATCH dead; 400 rejected; else retry. */
export async function classify(response: Response): Promise<SendOutcome> {
  if (response.ok) {
    await response.body?.cancel();
    return { kind: "sent" };
  }
  let body: FcmErrorBody = {};
  try {
    body = await response.json();
  } catch {
    // Not JSON: judged by the status alone.
  }
  const code = fcmErrorCode(body);
  const reason = `${response.status} ${code ?? ""} ${body.error?.message ?? ""}`
    .trim();
  if (
    code === "UNREGISTERED" || code === "SENDER_ID_MISMATCH" ||
    response.status === 404
  ) {
    return { kind: "dead_device" };
  }
  if (response.status === 400) return { kind: "rejected", reason };
  return { kind: "retry", afterSeconds: retryAfterSeconds(response), reason };
}

// --- OAuth ------------------------------------------------------------------

export type ServiceAccount = {
  client_email: string;
  private_key: string;
  token_uri?: string;
};

const scope = "https://www.googleapis.com/auth/firebase.messaging";
const defaultTokenUri = "https://oauth2.googleapis.com/token";

function base64Url(bytes: Uint8Array): string {
  return encodeBase64(bytes).replace(/\+/g, "-").replace(/\//g, "_").replace(
    /=+$/,
    "",
  );
}

function pemToDer(pem: string): Uint8Array<ArrayBuffer> {
  const body = pem
    .replace(/-----BEGIN [^-]+-----/, "")
    .replace(/-----END [^-]+-----/, "")
    .replace(/\\n/g, "")
    .replace(/\s+/g, "");
  return decodeBase64(body);
}

/** The signed JWT a service account trades for an access token. */
export async function signAssertion(
  account: ServiceAccount,
  nowSeconds: number,
): Promise<string> {
  const encoder = new TextEncoder();
  const header = base64Url(
    encoder.encode(JSON.stringify({ alg: "RS256", typ: "JWT" })),
  );
  const claims = base64Url(encoder.encode(JSON.stringify({
    iss: account.client_email,
    scope,
    aud: account.token_uri ?? defaultTokenUri,
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  })));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(account.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      key,
      encoder.encode(`${header}.${claims}`),
    ),
  );
  return `${header}.${claims}.${base64Url(signature)}`;
}

/**
 * Access tokens for FCM from a service account, each kept for at most 55
 * minutes (Google's last an hour) and dropped on a 401.
 */
export class AccessTokens {
  #token: string | null = null;
  #expiresAt = 0;

  constructor(
    private readonly account: ServiceAccount,
    private readonly fetcher: typeof fetch = fetch,
    private readonly now: () => number = Date.now,
  ) {}

  async get(): Promise<string> {
    if (this.#token != null && this.now() < this.#expiresAt) return this.#token;
    const nowSeconds = Math.floor(this.now() / 1000);
    const assertion = await signAssertion(this.account, nowSeconds);
    const response = await this.fetcher(
      this.account.token_uri ?? defaultTokenUri,
      {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body: new URLSearchParams({
          grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
          assertion,
        }).toString(),
      },
    );
    if (!response.ok) {
      throw new Error(
        `access token: ${response.status} ${await response.text()}`,
      );
    }
    const body = await response.json() as {
      access_token: string;
      expires_in?: number;
    };
    const lifetime = Math.min(body.expires_in ?? 3600, 55 * 60);
    this.#token = body.access_token;
    this.#expiresAt = this.now() + lifetime * 1000;
    return this.#token;
  }

  invalidate(): void {
    this.#token = null;
    this.#expiresAt = 0;
  }
}

/** Sends one FCM message; a network failure is a retry. */
export async function send(
  projectId: string,
  tokens: AccessTokens,
  message: FcmMessage,
  fetcher: typeof fetch = fetch,
): Promise<SendOutcome> {
  let response: Response;
  try {
    response = await fetcher(
      `https://fcm.googleapis.com/v1/projects/${
        encodeURIComponent(projectId)
      }/messages:send`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${await tokens.get()}`,
        },
        body: JSON.stringify(message),
      },
    );
  } catch (error) {
    return { kind: "retry", afterSeconds: null, reason: `network: ${error}` };
  }
  if (response.status === 401) tokens.invalidate();
  return classify(response);
}
