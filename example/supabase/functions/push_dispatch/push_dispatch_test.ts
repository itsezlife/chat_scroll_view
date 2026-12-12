import {
  assert,
  assertEquals,
  assertMatch,
  assertRejects,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import {
  AccessTokens,
  apnsCategory,
  buildMessage,
  classify,
  fallbackText,
  send,
} from "./fcm.ts";
import type { FcmMessage, SendOutcome } from "./fcm.ts";
import type { ClaimedPush, PushQueue } from "./handler.ts";
import { authorized, drain } from "./handler.ts";
import type { MessageNotice, Notice, Wire } from "./notice.ts";
import {
  decodeBase64,
  encodeBase64,
  maxSealedLength,
  open,
  seal,
  sealWithinLimit,
} from "./notice.ts";
import fixtureJson from "./fixtures/notice_v1.json" with { type: "json" };

type Fixture = {
  key: string;
  key_id: string;
  cases: Array<
    { nonce: string; plaintext: string; notice: Notice; wire: Wire }
  >;
};

const fixture = fixtureJson as unknown as Fixture;

const message: MessageNotice = {
  k: "msg",
  pts: 42,
  chat: 7,
  chat_kind: 1,
  chat_title: "Team",
  msg: 105,
  sender: "Anna Lee",
  sender_id: 3,
  text: "See you at 5",
  mention: false,
  silent: false,
  date: 1800000000,
};

// --- The wire ---------------------------------------------------------------

Deno.test("seal with the fixture's key and nonce gives the fixture's wire", async () => {
  for (const c of fixture.cases) {
    assertEquals(JSON.stringify(c.notice), c.plaintext);
    const wire = await seal(
      c.notice,
      fixture.key,
      fixture.key_id,
      decodeBase64(c.nonce),
    );
    assertEquals(wire, c.wire);
  }
});

Deno.test("open gives back the fixture's notice", async () => {
  for (const c of fixture.cases) {
    assertEquals(await open(c.wire, fixture.key), c.notice);
  }
});

Deno.test("a fresh seal round-trips and never repeats its nonce", async () => {
  const a = await seal(message, fixture.key, fixture.key_id);
  const b = await seal(message, fixture.key, fixture.key_id);
  assert(a.p !== b.p);
  assertEquals(await open(a, fixture.key), message);
  assertEquals(a.v, "1");
  assertEquals(a.kid, fixture.key_id);
});

Deno.test("a tampered wire or another key does not open", async () => {
  const wire = fixture.cases[0].wire;
  const bytes = decodeBase64(wire.p);
  bytes[bytes.length - 1] ^= 1;
  await assertRejects(() =>
    open({ ...wire, p: encodeBase64(bytes) }, fixture.key)
  );
  const other = encodeBase64(new Uint8Array(32).fill(9));
  await assertRejects(() => open(wire, other));
});

Deno.test("a key that is not 32 bytes is refused", async () => {
  await assertRejects(() =>
    seal(message, encodeBase64(new Uint8Array(16)), fixture.key_id)
  );
});

Deno.test("a notice too long for FCM loses most of its text", async () => {
  const long: MessageNotice = {
    ...message,
    text: "ж".repeat(4000),
    avatar: "https://example.invalid/a.png",
  };
  const wire = await sealWithinLimit(long, fixture.key, fixture.key_id);
  assert(wire.p.length <= maxSealedLength);
  const opened = await open(wire, fixture.key) as MessageNotice;
  assertEquals(opened.text, "ж".repeat(64));
  assertEquals(opened.avatar, undefined);
  assertEquals(opened.msg, 105);
});

// --- The FCM request --------------------------------------------------------

const wire: Wire = { v: "1", kid: "kid", p: "sealed" };

Deno.test("Android: a data message, high priority for a message, normal for a clear", () => {
  assertEquals(
    buildMessage({ platform: "android", token: "t1" }, message, wire),
    {
      message: {
        token: "t1",
        data: { v: "1", kid: "kid", p: "sealed" },
        android: { priority: "HIGH", ttl: "86400s" },
      },
    },
  );
  const clear = buildMessage({ platform: "android", token: "t1" }, {
    k: "read",
    pts: 1,
    chat: 7,
    max_id: 9,
  }, wire);
  assertEquals(clear.message.android?.priority, "NORMAL");
  assertEquals(clear.message.apns, undefined);
});

Deno.test("iOS: an alert for the extension, threaded by chat, with a category", () => {
  const built = buildMessage(
    { platform: "ios", token: "t2", locale: "ru-RU" },
    message,
    wire,
  );
  assertEquals(built.message.token, "t2");
  assertEquals(built.message.data, wire);
  assertEquals(built.message.android, undefined);
  const apns = built.message.apns!;
  assertEquals(apns.headers["apns-push-type"], "alert");
  assertEquals(apns.headers["apns-priority"], "10");
  assertMatch(apns.headers["apns-expiration"], /^\d+$/);
  assertEquals(apns.payload.aps, {
    alert: { body: "Новое сообщение" },
    "mutable-content": 1,
    "thread-id": "7",
    category: "gr",
    sound: "default",
  });
});

Deno.test("iOS: a silent message has no sound", () => {
  const built = buildMessage({ platform: "ios", token: "t2" }, {
    ...message,
    silent: true,
  }, wire);
  assertEquals(built.message.apns!.payload.aps.sound, undefined);
  assertEquals(built.message.apns!.payload.aps.alert, { body: "New message" });
});

Deno.test("iOS: a clear is a background push", () => {
  const built = buildMessage({ platform: "ios", token: "t2" }, {
    k: "del",
    pts: 1,
    chat: 7,
    ids: [3],
  }, wire);
  assertEquals(built.message.apns, {
    headers: { "apns-push-type": "background", "apns-priority": "5" },
    payload: { aps: { "content-available": 1 } },
  });
});

Deno.test("categories and fallback texts", () => {
  assertEquals([0, 1, 2].map(apnsCategory), ["r", "gr", "c"]);
  assertEquals(fallbackText(null), "New message");
  assertEquals(fallbackText("de_DE"), "New message");
  assertEquals(fallbackText("ru"), "Новое сообщение");
});

// --- FCM answers -------------------------------------------------------------

function fcmError(
  status: number,
  errorCode?: string,
  headers?: HeadersInit,
): Response {
  return new Response(
    JSON.stringify({
      error: {
        code: status,
        status: "X",
        message: "m",
        details: errorCode
          ? [{
            "@type": "type.googleapis.com/google.firebase.fcm.v1.FcmError",
            errorCode,
          }]
          : [],
      },
    }),
    { status, headers },
  );
}

Deno.test("classify: sent, dead tokens, refused requests, retries", async () => {
  assertEquals(await classify(new Response("{}", { status: 200 })), {
    kind: "sent",
  });
  assertEquals(await classify(fcmError(404, "UNREGISTERED")), {
    kind: "dead_device",
  });
  assertEquals(await classify(fcmError(400, "UNREGISTERED")), {
    kind: "dead_device",
  });
  assertEquals(await classify(fcmError(403, "SENDER_ID_MISMATCH")), {
    kind: "dead_device",
  });
  assertEquals(
    (await classify(fcmError(400, "INVALID_ARGUMENT"))).kind,
    "rejected",
  );
  assertEquals(
    await classify(fcmError(429, "QUOTA_EXCEEDED", { "Retry-After": "30" })),
    { kind: "retry", afterSeconds: 30, reason: "429 QUOTA_EXCEEDED m" },
  );
  const unavailable = await classify(fcmError(503, "UNAVAILABLE"));
  assertEquals(unavailable.kind, "retry");
  assertEquals(
    (unavailable as { afterSeconds: number | null }).afterSeconds,
    null,
  );
  assertEquals(
    (await classify(new Response("oops", { status: 500 }))).kind,
    "retry",
  );
});

// --- OAuth and send -----------------------------------------------------------

async function testAccount() {
  const pair = await crypto.subtle.generateKey(
    {
      name: "RSASSA-PKCS1-v1_5",
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: "SHA-256",
    },
    true,
    ["sign", "verify"],
  );
  const der = new Uint8Array(
    await crypto.subtle.exportKey("pkcs8", pair.privateKey),
  );
  const pem = `-----BEGIN PRIVATE KEY-----\n${
    encodeBase64(der).replace(/.{64}/g, "$&\n")
  }\n-----END PRIVATE KEY-----\n`;
  return {
    account: {
      client_email: "push@project.iam.gserviceaccount.com",
      private_key: pem,
    },
    publicKey: pair.publicKey,
  };
}

function fromBase64Url(text: string): Uint8Array<ArrayBuffer> {
  const padded = text.replace(/-/g, "+").replace(/_/g, "/") +
    "===".slice((text.length + 3) % 4);
  return decodeBase64(padded);
}

type Call = { url: string; init: RequestInit };

function mockFetch(
  answer: (call: Call) => Response,
): { fetcher: typeof fetch; calls: Call[] } {
  const calls: Call[] = [];
  const fetcher = ((input: string | URL | Request, init?: RequestInit) => {
    const call = { url: String(input), init: init ?? {} };
    calls.push(call);
    return Promise.resolve(answer(call));
  }) as typeof fetch;
  return { fetcher, calls };
}

Deno.test("an access token comes from a signed service account assertion and is kept", async () => {
  const { account, publicKey } = await testAccount();
  const { fetcher, calls } = mockFetch(() =>
    new Response(
      JSON.stringify({ access_token: "ya29.token", expires_in: 3599 }),
    )
  );
  let now = 1_800_000_000_000;
  const tokens = new AccessTokens(account, fetcher, () => now);

  assertEquals(await tokens.get(), "ya29.token");
  assertEquals(await tokens.get(), "ya29.token");
  assertEquals(calls.length, 1);

  const call = calls[0];
  assertEquals(call.url, "https://oauth2.googleapis.com/token");
  const form = new URLSearchParams(call.init.body as string);
  assertEquals(
    form.get("grant_type"),
    "urn:ietf:params:oauth:grant-type:jwt-bearer",
  );
  const [header, claims, signature] = form.get("assertion")!.split(".");
  assertEquals(JSON.parse(new TextDecoder().decode(fromBase64Url(header))), {
    alg: "RS256",
    typ: "JWT",
  });
  assertEquals(JSON.parse(new TextDecoder().decode(fromBase64Url(claims))), {
    iss: "push@project.iam.gserviceaccount.com",
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: 1_800_000_000,
    exp: 1_800_003_600,
  });
  assert(
    await crypto.subtle.verify(
      "RSASSA-PKCS1-v1_5",
      publicKey,
      fromBase64Url(signature),
      new TextEncoder().encode(`${header}.${claims}`),
    ),
  );

  now += 56 * 60 * 1000;
  await tokens.get();
  assertEquals(calls.length, 2, "renewed after 55 minutes");
});

Deno.test("a send posts to the project's messages:send with the token; a 401 drops the token", async () => {
  const { account } = await testAccount();
  const tokenFetch = mockFetch(() =>
    new Response(JSON.stringify({ access_token: "tok", expires_in: 3600 }))
  );
  const tokens = new AccessTokens(account, tokenFetch.fetcher);
  const built = buildMessage(
    { platform: "android", token: "t1" },
    message,
    wire,
  );

  const ok = mockFetch(() =>
    new Response(JSON.stringify({ name: "projects/p/messages/1" }))
  );
  assertEquals(await send("demo-project", tokens, built, ok.fetcher), {
    kind: "sent",
  });
  assertEquals(
    ok.calls[0].url,
    "https://fcm.googleapis.com/v1/projects/demo-project/messages:send",
  );
  assertEquals(ok.calls[0].init.method, "POST");
  assertEquals(
    (ok.calls[0].init.headers as Record<string, string>).Authorization,
    "Bearer tok",
  );
  assertEquals(JSON.parse(ok.calls[0].init.body as string), built);

  const denied = mockFetch(() => fcmError(401, "THIRD_PARTY_AUTH_ERROR"));
  assertEquals(
    (await send("demo-project", tokens, built, denied.fetcher)).kind,
    "retry",
  );
  await tokens.get();
  assertEquals(tokenFetch.calls.length, 2, "a new token after a 401");

  const offline =
    (() => Promise.reject(new TypeError("offline"))) as typeof fetch;
  assertEquals(
    (await send("demo-project", tokens, built, offline)).kind,
    "retry",
  );
});

// --- The drain ----------------------------------------------------------------

function claimed(
  id: number,
  deviceId: number,
  notice: Notice = message,
): ClaimedPush {
  return {
    id,
    device: {
      id: deviceId,
      platform: deviceId % 2 === 0 ? "ios" : "android",
      token: `t${deviceId}`,
      key_id: fixture.key_id,
      key: fixture.key,
      locale: "en",
    },
    notice,
  };
}

class FakeQueue implements PushQueue {
  claims: number[] = [];
  doneIds: number[] = [];
  retries: Array<{ ids: number[]; after: number | null }> = [];
  dropped: number[] = [];
  constructor(private batches: ClaimedPush[][]) {}
  claim(limit: number) {
    this.claims.push(limit);
    return Promise.resolve(this.batches.shift() ?? []);
  }
  done(ids: number[]) {
    this.doneIds.push(...ids);
    return Promise.resolve();
  }
  retry(ids: number[], after: number | null) {
    this.retries.push({ ids, after });
    return Promise.resolve();
  }
  dropDevices(ids: number[]) {
    this.dropped.push(...ids);
    return Promise.resolve();
  }
}

Deno.test("drain sends each push sealed for its device and reports every outcome", async () => {
  const queue = new FakeQueue([[
    claimed(1, 11),
    claimed(2, 12),
    claimed(3, 13),
    claimed(4, 13, { k: "read", pts: 43, chat: 7, max_id: 105 }),
    claimed(5, 15),
    claimed(6, 17),
    { ...claimed(7, 19), device: { ...claimed(7, 19).device, key: "bad" } },
  ]]);
  const sent: FcmMessage[] = [];
  const outcomes: Record<string, SendOutcome> = {
    t11: { kind: "sent" },
    t12: { kind: "sent" },
    t13: { kind: "dead_device" },
    t15: { kind: "retry", afterSeconds: null, reason: "503" },
    t17: { kind: "retry", afterSeconds: 120, reason: "429" },
  };
  const result = await drain(queue, (m) => {
    sent.push(m);
    return Promise.resolve(outcomes[m.message.token]);
  }, { batchSize: 10, log: () => {} });

  assertEquals(result, { sent: 2, retried: 2, rejected: 1, dead_devices: 1 });
  assertEquals(queue.doneIds.sort(), [1, 2, 7]);
  assertEquals(queue.dropped, [13]);
  assertEquals(queue.retries, [{ ids: [5], after: null }, {
    ids: [6],
    after: 120,
  }]);
  assertEquals(
    queue.claims,
    [10],
    "a claim that came back short ends the drain",
  );

  const toIos = sent.find((m) => m.message.token === "t12")!;
  assertEquals(await open(toIos.message.data, fixture.key), message);
  assert(toIos.message.apns != null);
});

Deno.test("drain claims again while claims come back full, within its budget", async () => {
  const queue = new FakeQueue([[claimed(1, 11), claimed(2, 11)], [
    claimed(3, 11),
  ]]);
  const result = await drain(queue, () => Promise.resolve({ kind: "sent" }), {
    batchSize: 2,
  });
  assertEquals(result.sent, 3);
  assertEquals(queue.claims, [2, 2]);

  let clock = 0;
  const slow = new FakeQueue([[claimed(1, 11), claimed(2, 11)], [
    claimed(3, 11),
    claimed(4, 11),
  ]]);
  await drain(slow, () => {
    clock += 30_000;
    return Promise.resolve({ kind: "sent" });
  }, { batchSize: 2, concurrency: 1, budgetMs: 40_000, now: () => clock });
  assertEquals(slow.claims, [2], "no new round past the budget");
});

Deno.test("only the shared secret as a bearer token is let in", () => {
  assert(authorized("Bearer s3cret", "s3cret"));
  assert(!authorized("Bearer s3cre", "s3cret"));
  assert(!authorized("Bearer s3cret!", "s3cret"));
  assert(!authorized(null, "s3cret"));
  assert(!authorized("Bearer ", ""));
});
