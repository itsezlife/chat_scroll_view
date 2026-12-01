# ADR 051: The local message cache

A chat already read opens and scrolls without a connection, and after a
restart. The device keeps a **message cache**: rows by chat and message id,
plus the id spans known **complete** (written whole from the server; every
other id is a hole). A source answers a complete span from the cache at once
and refreshes it from the server behind. The cache is **disposable**: it
holds only what the server has, and a schema it cannot migrate is dropped and
filled again.

**Status**: Proposed (2026-12-01, offline-first spec ticket O7; the
migration rules were decided by the maintainer the same day)  
**Date**: 2026-12-01  
**Relates to**: [ADR 001](001-message-id-scheme.md) / [ADR 002](002-position-model.md)
(sequential ids per chat, full-chunk fetches, absent marking),
[ADR 020](020-package-topology.md) (amended below: `message_cache_drift`),
[ADR 023](023-data-layering-and-persistence.md) (seams in `content_model`, adapters in their own package),
[ADR 048](048-outgoing-messages.md) (the outbox's journal and the provisional tail),
[ADR 050](050-diagnostics-events.md) (diagnostics events)

Spec: `.scratch/offline-first/spec.md` (O7, "O7 migrations"); research:
`.scratch/offline-first/telegram-research.md` section C.

## Context

The viewport pages by full chunks through `fetchRange(fromId, toId)` and
marks an id missing from a fetched chunk absent. Every source read the
network on every fetch, so a chat showed nothing offline, and after a restart
nothing until the server answered.

The reference clients differ. Android keeps one SQLite database of messages
(the serialized message as a blob beside a few query columns) and a table of
**holes**, the id ranges it does not hold; it reads the database first and
asks the server when the window touches a hole, and a server page closes the
hole it covers (`MessagesStorage` `messages_v2` / `messages_holes`,
`putMessages` → `closeHolesInTable`). iOS keeps messages in Postbox with
holes per peer, fills a hole when a view reaches it, and when it cannot
replay what it missed it **validates the visible rows** by a hash of the
history and deletes ids the server no longer has
(`HistoryViewStateValidation`). iOS also **drops the database** when no
upgrade path exists (`Postbox.swift`, `Upgrades.swift`). Desktop keeps no
message database; web keeps the dialog list only.

Our backend has no update sequence to replay (Supabase realtime is best
effort), ids are sequential per chat, and chunks are the fetch unit, so a
span of chunks is the natural unit of "known".

## Decision

### The seam (`content_model`)

`MessageCache`, a pure-Dart seam with a fake and a contract suite, as every
data seam ([ADR 023](023-data-layering-and-persistence.md)):

| Member | Meaning |
| --- | --- |
| `read(chat, fromId, toId)` | the live rows of the span and whether it is `complete` |
| `write(chat, fromId, toId, rows)` | the server's answer for the span, in one step: rows stored, every other row of the span a tombstone, the span complete |
| `put(chat, rows)` / `delete(chat, ids)` | a row upserted / tombstoned without changing which spans are complete |
| `readBounds` / `writeBounds` | the chat's known span (oldest, newest, reached ends) for a launch without a connection |
| `clearChat` / `clear` | drop one chat / everything |

A row (`CachedMessage`) has the few fields the cache could query by (id,
sender, created and updated time; chat and the tombstone flag are the
store's) and a **body**: the host's encoding of the rest, versioned by the
host's codec. A model change goes through the codec; a body it cannot read
sends its span back to the server.

Holes are kept inverted, as complete spans: the cache answers only for a span
inside one, so there is no hole arithmetic below the chunk.

### The drift implementation (`message_cache_drift`)

Three SQLite tables (`cached_messages`, `complete_spans` kept disjoint by
merging on write, `chat_bounds`), times in microseconds. drift's
`schemaVersion` with stepwise `onUpgrade` from the generated step helpers,
schema snapshots and migration tests from version 1 (`drift_dev
make-migrations`). Version 2 adds the `(chat_id, updated_at)` index the
catch-up reads by. **A database no step leads from (a downgrade, a removed
step) or a step that fails is dropped and made anew**; the host is told
(`MessageCacheDropped`). The package is pure Dart: the host opens the
executor (a file on a background isolate on native platforms; drift's
WebAssembly build on the web).

### Cache first, then refresh (`chat_ui`, `CachedChatHistory`)

A mixin on `ChatDataSource`: the source implements `fetchFromServer`, and
`fetchRange` becomes:

| The cache holds the span | `fetchRange` |
| --- | --- |
| complete, and every row decodes | the cache's rows at once; then a **refresh**: the server's span, compared with what was served |
| otherwise (a hole, a body that does not decode, the cache failing) | the server's answer, written back with `write`; a server failure fails the fetch as before |

A refresh that finds the server's span different writes it (tombstoning the
ids it lacks) and marks the span's loaded chunks stale with the new
`ChatDataSource.invalidateRange`. Their refetch is answered from the now
fresh cache and needs no second refresh. The change reaches the screen
through the viewport's own fetch path, so a deleted id goes absent, the
provisional tail is respected, and nothing new is invented for edits. The
viewport's `invalidate` on open, and any later `invalidate` (a reconnect, a
catch-up), therefore still freshen what is shown: each refetched span is
served from the cache and refreshed.

What the cache holds is only the server's: a provisional row (the outbox's,
`identityOf`) or a held row is never written. The mixin follows the chat's
own changes through the mutation listener: a confirmed row inserted, updated
or inserted by the tail move is `put`, a confirmed row removed is a
tombstone. A silent upsert (a realtime message) is written by
`rememberMessages`. The known span is kept on every boundary change and
seeded by `restoreBoundsFromCache` for a launch that cannot reach the server.
A cache that fails is reported (`CachedChatHistoryOp.cacheFailed`) and never
fails a fetch.

### Not in the cache

The outbox's publish journal and the pending action log
([ADR 048](048-outgoing-messages.md), O4, O5) hold the user's unsent actions.
They stay in their own versioned journals with strict codecs and are never
dropped; the cache may be.

### The example

The backend chat mixes in `CachedChatHistory` with a versioned JSON codec of
its messages (`ChatMessageCacheCodec`). Its connect falls back to the cached
known span when `load_chat` cannot be reached, and counts its first realtime
subscribe as a reconnect (newest id read again, every loaded span refreshed).
Its open window (the warm of the rows a chat opens at) reads the cache. The
read mark, offline, is none: the saved reading position still opens the
chat. The cache is a SQLite file in the app's cache folder; the chat list's
"Clear message cache" action clears it.

## Consequences

- A chat read before opens offline at its saved reading position with its
  last rows; a span never read fails offline as before (retry on reconnect).
- A request that spans a hole and a complete chunk goes to the server whole:
  offline, the complete chunk beside a hole is not shown until the hole is
  read. Answering part of a request would mark the hole's ids absent.
- A refresh costs one server read per span served from the cache. The cache
  replaces no fetch; it puts the cached answer before it.
- A confirmed message the user edits is written as edited at once. A pending
  edit (O4) that the server later refuses is reverted through
  `updateMessage`, which writes the confirmed text back.
- The web opens no cache until the app ships drift's WebAssembly files; it
  reads every chat from the server as before.
- A message with media is not cached by the example's codec (no stored form
  of a media item yet); a span holding one stays the server's.

## Seam for the catch-up (O8)

O8 adds a per-chat change cursor and server tombstones. It writes what it
learns with `put` and `delete` (inserts, edits and tombstones outside a
chunk fetch), keeps its cursor beside the bounds, reads by the
`updated_at` index, and then calls `invalidate` (or `invalidateRange` for
the spans it touched) so the shown spans are served again. A gap too large to
replay marks spans stale instead of wiping: the mixin's refresh-on-serve
already revalidates every span shown.

## Rejected

| Alternative | Why not |
| --- | --- |
| A table of holes (what is missing) | The complete spans are the same fact inverted, and a read asks the one question the cache answers: "is this span complete?" |
| Applying a refresh's changes as mutations (`updateMessages`, `removeMessages`) | A second path beside the fetch for the provisional tail, absent marking and held rows; the refetch from the fresh cache gives the same result through the path that already handles them |
| One column per message field | Every model change becomes a schema migration of a cache that is thrown away on failure anyway |
| The outbox's rows in the cache | A migration may drop the cache; unsent actions must never be dropped |
| Serving a complete span with no refresh for a while (a freshness window) | The viewport's `invalidate` on open would no longer freshen the window |
| The caching layer as a decorator `ChatDataSource` | A data source owns chunks and boundaries; two of them would hold two copies of the chat's state |

## Package topology

`message_cache_drift` joins the graph ([ADR 020](020-package-topology.md),
amendment of 2026-12-01): `content_model` and `drift` only, nothing in the
workspace depends on it but the example.
