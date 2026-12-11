/**
 * push_dispatch handler — drains push_queue.
 *
 * Called by pg_net (a kick after each write that queued pushes, and the
 * pg_cron drain job every minute while rows are due) with
 * `Authorization: Bearer <PUSH_DISPATCH_SECRET>`; body ignored.
 *
 * Each round claims up to [batchSize] due rows (push_claim holds them for
 * 60 s), seals each notice with its device's key, sends it through FCM
 * and reports: sent or refused rows done, dead devices dropped (their rows
 * with them), the rest retried with backoff (push_retry). Rounds go on
 * while a claim comes back full and the time budget lasts.
 *
 * Response: `{ sent, retried, rejected, dead_devices }`.
 *
 * Needs migration 20261212000000_push_notifications.sql.
 */

import type { FcmMessage, Platform, SendOutcome } from "./fcm.ts";
import { buildMessage } from "./fcm.ts";
import type { Notice } from "./notice.ts";
import { sealWithinLimit } from "./notice.ts";

/** One row push_claim answers. */
export type ClaimedPush = {
  id: number;
  device: {
    id: number;
    platform: Platform;
    token: string;
    key_id: string;
    key: string;
    locale: string | null;
  };
  notice: Notice;
};

/** The queue's calls (push_claim, push_done, push_retry, push_drop_devices). */
export interface PushQueue {
  claim(limit: number): Promise<ClaimedPush[]>;
  done(ids: number[]): Promise<void>;
  retry(ids: number[], afterSeconds: number | null): Promise<void>;
  dropDevices(deviceIds: number[]): Promise<void>;
}

export type Sender = (message: FcmMessage) => Promise<SendOutcome>;

export type DrainOptions = {
  batchSize?: number;
  concurrency?: number;
  /** Stop starting rounds after this long (ms). */
  budgetMs?: number;
  now?: () => number;
  log?: (line: string) => void;
};

export type DrainResult = {
  sent: number;
  retried: number;
  rejected: number;
  dead_devices: number;
};

async function inPool<T, R>(
  items: T[],
  limit: number,
  work: (item: T) => Promise<R>,
): Promise<R[]> {
  const results = new Array<R>(items.length);
  let next = 0;
  const workers = Array.from(
    { length: Math.min(limit, items.length) },
    async () => {
      while (next < items.length) {
        const i = next++;
        results[i] = await work(items[i]);
      }
    },
  );
  await Promise.all(workers);
  return results;
}

/** Drains the queue through [send]. */
export async function drain(
  queue: PushQueue,
  send: Sender,
  options: DrainOptions = {},
): Promise<DrainResult> {
  const batchSize = options.batchSize ?? 500;
  const concurrency = options.concurrency ?? 20;
  const budgetMs = options.budgetMs ?? 40_000;
  const now = options.now ?? Date.now;
  const log = options.log ?? ((line: string) => console.warn(line));
  const started = now();
  const result: DrainResult = {
    sent: 0,
    retried: 0,
    rejected: 0,
    dead_devices: 0,
  };

  while (now() - started < budgetMs) {
    const items = await queue.claim(batchSize);
    if (items.length === 0) break;

    const outcomes = await inPool(
      items,
      concurrency,
      async (item): Promise<SendOutcome> => {
        try {
          const wire = await sealWithinLimit(
            item.notice,
            item.device.key,
            item.device.key_id,
          );
          return await send(buildMessage(item.device, item.notice, wire));
        } catch (error) {
          // A key that does not import, a notice that does not encode: never
          // sendable.
          return { kind: "rejected", reason: `${error}` };
        }
      },
    );

    const done: number[] = [];
    const dead = new Set<number>();
    const retryNow: number[] = [];
    const retryLater = new Map<number, number[]>();
    items.forEach((item, i) => {
      const outcome = outcomes[i];
      switch (outcome.kind) {
        case "sent":
          result.sent++;
          done.push(item.id);
          break;
        case "rejected":
          result.rejected++;
          log(`push ${item.id} rejected: ${outcome.reason}`);
          done.push(item.id);
          break;
        case "dead_device":
          dead.add(item.device.id);
          break;
        case "retry":
          result.retried++;
          log(`push ${item.id} retried: ${outcome.reason}`);
          if (outcome.afterSeconds == null) {
            retryNow.push(item.id);
          } else {
            const ids = retryLater.get(outcome.afterSeconds) ?? [];
            ids.push(item.id);
            retryLater.set(outcome.afterSeconds, ids);
          }
          break;
      }
    });
    result.dead_devices += dead.size;

    if (done.length > 0) await queue.done(done);
    if (dead.size > 0) await queue.dropDevices([...dead]);
    if (retryNow.length > 0) await queue.retry(retryNow, null);
    for (const [after, ids] of retryLater) await queue.retry(ids, after);

    if (items.length < batchSize) break;
  }
  return result;
}

/** Whether [header] is `Bearer <secret>`, compared in constant time. */
export function authorized(header: string | null, secret: string): boolean {
  if (!secret) return false;
  const encoder = new TextEncoder();
  const have = encoder.encode(header ?? "");
  const want = encoder.encode(`Bearer ${secret}`);
  let diff = have.length ^ want.length;
  for (let i = 0; i < want.length; i++) diff |= (have[i] ?? 0) ^ want[i];
  return diff === 0;
}
