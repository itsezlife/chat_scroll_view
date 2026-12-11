/**
 * The notice a push carries, encrypted for one device.
 *
 * Wire (the push's data, every value a string, as FCM requires):
 * `{ "v": "1", "kid": "<base64 key id>", "p": "<base64 nonce ‖ ciphertext ‖ tag>" }`
 * where `p` is AES-256-GCM over the UTF-8 JSON of the notice with the
 * device's 32-byte key, a random 12-byte nonce, a 16-byte tag and no
 * associated data. Base64 is standard, with padding.
 *
 * The notice (push_claim builds it; absent keys mean null):
 * - `{ k: "msg", pts, chat, chat_kind, chat_title, chat_avatar?, msg,
 *   sender, sender_id, avatar?, text?, media?, mention, silent, date }`
 * - `{ k: "read", pts, chat, max_id }`
 * - `{ k: "del", pts, chat, ids }`
 *
 * `fixtures/notice_v1.json` holds a key, a nonce, a notice and the wire
 * they make, for the device's decoder to test against.
 */

export const wireVersion = "1";

export type MessageNotice = {
  k: "msg";
  pts: number;
  chat: number;
  chat_kind: number;
  chat_title: string;
  chat_avatar?: string;
  msg: number;
  sender: string;
  sender_id: number;
  avatar?: string;
  text?: string;
  media?: string;
  mention: boolean;
  silent: boolean;
  date: number;
};

export type ReadNotice = {
  k: "read";
  pts: number;
  chat: number;
  max_id: number;
};

export type DeleteNotice = {
  k: "del";
  pts: number;
  chat: number;
  ids: number[];
};

export type Notice = MessageNotice | ReadNotice | DeleteNotice;

export type Wire = { v: string; kid: string; p: string };

/** The largest `p` sent; a longer notice loses most of its text first. */
export const maxSealedLength = 3000;

export function encodeBase64(bytes: Uint8Array): string {
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary);
}

export function decodeBase64(text: string): Uint8Array<ArrayBuffer> {
  const binary = atob(text);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

async function importKey(keyBase64: string): Promise<CryptoKey> {
  const raw = decodeBase64(keyBase64);
  if (raw.length !== 32) throw new Error("the device key must be 32 bytes");
  return await crypto.subtle.importKey("raw", raw, "AES-GCM", false, [
    "encrypt",
    "decrypt",
  ]);
}

/**
 * Encrypts [notice] for the device of [keyBase64] / [keyIdBase64]. A
 * [nonce] is for tests only; a push always takes a fresh random one.
 */
export async function seal(
  notice: Notice,
  keyBase64: string,
  keyIdBase64: string,
  nonce: Uint8Array<ArrayBuffer> = crypto.getRandomValues(new Uint8Array(12)),
): Promise<Wire> {
  if (nonce.length !== 12) throw new Error("the nonce must be 12 bytes");
  const key = await importKey(keyBase64);
  const plain = new TextEncoder().encode(JSON.stringify(notice));
  const sealed = new Uint8Array(
    await crypto.subtle.encrypt(
      { name: "AES-GCM", iv: nonce, tagLength: 128 },
      key,
      plain,
    ),
  );
  const out = new Uint8Array(nonce.length + sealed.length);
  out.set(nonce, 0);
  out.set(sealed, nonce.length);
  return { v: wireVersion, kid: keyIdBase64, p: encodeBase64(out) };
}

/**
 * [seal], with a message notice's text cut when the sealed notice would
 * be longer than [maxSealedLength] (FCM takes at most 4 KB of data).
 */
export async function sealWithinLimit(
  notice: Notice,
  keyBase64: string,
  keyIdBase64: string,
): Promise<Wire> {
  let wire = await seal(notice, keyBase64, keyIdBase64);
  if (wire.p.length <= maxSealedLength || notice.k !== "msg") return wire;
  const shorter: MessageNotice = { ...notice };
  if (shorter.text != null) {
    shorter.text = [...shorter.text].slice(0, 64).join("");
  }
  shorter.chat_title = [...shorter.chat_title].slice(0, 32).join("");
  shorter.sender = [...shorter.sender].slice(0, 32).join("");
  delete shorter.chat_avatar;
  delete shorter.avatar;
  wire = await seal(shorter, keyBase64, keyIdBase64);
  return wire;
}

/** Decrypts a wire with the device's key: what the device does. */
export async function open(wire: Wire, keyBase64: string): Promise<Notice> {
  if (wire.v !== wireVersion) throw new Error(`unknown wire version ${wire.v}`);
  const key = await importKey(keyBase64);
  const bytes = decodeBase64(wire.p);
  const plain = await crypto.subtle.decrypt(
    { name: "AES-GCM", iv: bytes.subarray(0, 12), tagLength: 128 },
    key,
    bytes.subarray(12),
  );
  return JSON.parse(new TextDecoder().decode(plain)) as Notice;
}
