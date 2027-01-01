# content_model

Pure-Dart value types that identify and group catalog content (stickers,
GIFs, custom and unicode emoji), formatted text (`RichText`), and the seams
through which packages reach data. Change notification is the pure-Dart
[`package:listen`](https://pub.dev/packages/listen) (`Listenable`,
`ValueListenable`, `ChangeNotifier`, `ValueNotifier`), not a type of this
package. No Flutter, no I/O, two dependencies (`meta`, `listen`), plus
`package:test` for the opt-in `testing.dart`. Every other package in the workspace speaks these
types, so it depends on no workspace package (`scripts/check` enforces both).

## Types

| Type | Role |
| --- | --- |
| `ContentKey` | The one closed identity: `unicode` (the exact sequence shown or sent), `document` (opaque id), `external` (web or inline-result id). Value equality; a stable string encoding (`encoded`, `parse`, `tryParse`) for storage. |
| `ContentDescriptor` | A key plus `SemanticKind` (what it is to the user) and `MediaForm` (how it renders), and facts known before loading: animated, tintable, locked, size, thumbnail, spoken name, and the `PackId` of the pack it belongs to (not identity). |
| `ContentDescriptorCodec` | A descriptor's stored form, the one `MediaItemCodec` embeds. |
| `MediaItem`, `MediaItemId`, `MediaItemKind` | One piece of media a message shows: an id, a `ContentDescriptor`, a kind and a per-item spoiler. The id is unique per chat: host-issued for attachments, `MediaItemId.linkPreviewOf(messageId, slot:)` for a link preview's photo or media, with a lossless string form (`toString`, `parse`, `tryParse`). The kind (`photo`, `video`, `animation`, `file`, `custom(tag)`) has a stable `value`, decodes unknown values as `custom`, and `fromDescriptor` gives a default from the media form and MIME type; the host's kind wins. |
| `AudioDetails`, `Waveform` | What only audio has: a voice's waveform (kept as received, read as peaks 0 to 31, any length), or a track's title, performer and cover key. Optional: an item without them still draws. |
| `MediaLifetime` | How long an item can be seen once opened: for good, once, or a number of seconds. |
| `MusicPolicy` | What counts as music, what a track is called when tags are missing, and where its cover comes from; `android`, `ios`, `desktop`, `web`, or a host's own. |
| `Collection` | `CollectionId` + `CollectionMetadata` + `CollectionContents` (`idle`, `loading`, `loaded` with `CollectionItem`s and a `PageToken`, `failed`). Sets, personal lists, search results and trending are all collections. |
| `EmojiEntry` | A base unicode key and its variants. Each variant is its own key, tagged with `EmojiModifiers` (ordered tones, gender). |
| `InlineContentRef` | A key plus the mandatory plain-text alternative, for content embedded in text. |
| `RichText` | Plain text plus `Entity` spans (UTF-16 offset and length, and an `EntityKind`: bold, italic, underline, strike, spoiler, code, quote, link, mention, inline content). Always canonical, so equal meaning is equal value; edits (`insert`, `delete`, `replaceRange`, `slice`) keep the entities consistent; JSON in and out for drafts. |
| `EmojiOnlyText` | `EmojiOnlyText.of(RichText)`: whether a text is nothing but emoji by the chat-client emoji-only rule, and if so the ordered `EmojiOnly` items (a unicode sequence or a `document` key) with the line breaks between them. A pure function; the host calls it. |
| `RichTextMarkdown` | Opt-in, in `package:content_model/markdown.dart`: `RichText` to and from the markdown the viewport's markdown library reads. The host's helper for send, draft, edit-load and body materialise. |
| `CollectionSource`, `SearchSource` | Publish `Collection`s as immutable snapshots, with load and paging commands. Failure is a state, never an exception. |
| `RecentsStore`, `PreferenceStore` | Loaded, synchronous-read stores for picks (per `SemanticKind`, frequency then recency; `SemanticKind.reaction` keeps the reactions chosen apart from the emoji typed; `record`, `remove` one key, `clear`) and typed user choices (preferred variant per emoji, last page, dock preference). |
| `KeywordSource`, `KeywordPack` | Per-language search keywords, bundled or supplied by the host. |
| `GlyphSupport` | Which unicode keys the device draws, and the identity of its emoji art. Optimistic: `true` until known missing. |
| `KeyValueStore`, `StoredValue` | Namespaced, versioned string persistence; the only way logic packages reach durable storage. |
| `ContentResolver` | Batched async resolution of bare keys to descriptors. |
| `LinkPreviewResolver`, `LinkPreviewRequest`, `LinkPreviewState`, `LinkPreviewCompleter` | Candidate URLs, in text order, to the page a link preview shows. The request is a `ValueListenable<LinkPreviewState>` that starts `pending` and moves once to `loaded(page)` or `none`, with `cancel()` (no notification after it; idempotent). `LinkPreviewCompleter` is the producer side for an implementation. |
| `Pack`, `PackId`, `PackKind` | A published set of stickers, masks or custom emoji: id, kind, title, items in order, cover, official. Its listing is the collection `CollectionId.set(id)` (`Pack.collection`). Install state is not on it. |
| `PackSource`, `CachingPackSource` | A pack by id: `lookup` answers `found`, `notFound` or `failed` and never throws; `peek` answers without loading. Found packs are kept, concurrent lookups share one fetch. `CachingPackSource` is that memory tier over a host `PackFetch` (its own cache, then the remote). |
| `ContentLibrary`, `LibraryEdit`, `AppliedEdit` | The user's recent stickers, favourite stickers, saved GIFs (the GIF recents) and installed and archived packs per kind, one `ValueListenable` per list. Changed only by `apply(LibraryEdit)`, local first, with an optional undo window; edits commit in the order they were applied. |
| `LibraryStorage`, `KeyValueLibraryStorage`, `StoredContentLibrary` | Where a library commits: the whole state plus the edit. `KeyValueLibraryStorage` writes one versioned record per list over a `KeyValueStore`; a backend adapter sends the edit. `StoredContentLibrary.load` is the reference library, loaded before use. |
| `LinkPreview`, `LinkPreviewOptions` | A link preview page (`url`, `displayUrl`, an opaque `type`, site name, title, author, a `RichText` description, `photo` and `media` descriptors, duration, the `hasLargeMedia` hint) and the message's choices about it (`url`, `media`: `auto`, `small` or `large`, `removed`). |
| `LinkPreviewWire`, `MessageLinkPreview` | The codec of a message's `linkPreview` and `invertMedia` fields over a map the host owns (its message envelope or its draft record): JSON-compatible values, the description as markdown, `invertMedia` written only when true. Reading never throws: an absent field is no preview, and a value it does not expect becomes the safe default and a `linkPreview` / `codecTolerated` event (`LinkPreviewOp`). |
| `ChatDiagnostics`, `ChatEvent` | The diagnostics contract every chat package reports through: one process-wide policy, `ChatDiagnostics.current` (`silent` by default, `developer` for the `dart:developer` log under `chat.<category>`, `onEvent` for the host), and the structured event: level, closed `ChatEventCategory`, an operation from the emitting package's own enum over `DiagnosticOp`, `ChatCorrelation` ids, and a few numeric or short fields. No user content in an event. |
| `KeyValueRecentsStore`, `KeyValuePreferenceStore` | The reference `RecentsStore` and `PreferenceStore` over a `KeyValueStore`. Created only by their async `load`, which reads persisted state first, so no store exists unloaded. Structured, versioned JSON records, one namespace per package. |
| `SyncState`, `UpdateBatch`, `BatchPlace` | Account sync's cursor: the device's place in the account's update log (`pts`, the server's date), and a batch of the log with the cursor it moves to and by how much. `placeAfter(local)` is the apply rule: the batch `fits` (starts at the cursor), is a `duplicate`, or is past a `gap`. |
| `SyncUpdate` | One change from the log, sealed: `newMessage` (with its preview, whether outgoing, the sender's client message id, the server's unread count), `editMessage`, `deleteMessages` (the new top and counters when the server gives them), `messageReactions` (one message's whole picture, null when none is left), `readInbox` (with the count still unread), `readOutbox`, `chatSummary`, `chatRemoved`, `pinnedOrder`, `draft`, `chatTooLong`, and `unknown` for a kind this build does not know. |
| `Difference` | The server's answer to "what since my cursor", sealed: `empty`, `complete`, `slice` (apply, ask again from its state), `tooLong`. |
| `ChatSummary`, `ChatTopMessage`, `ChatDraft`, `ChatKind`, `ChatFolder`, `ChatOrder`, `EncodedChatRights` | What the chat list holds of one chat: title, kind, avatar version, top message, the server's unread / mention / reaction counts, read marks, marked unread, pinned rank, folder, draft, muted, `saved` (the user's own saved chat) and, where the server tells them with the chat, the user's `rights` (`EncodedChatRights`: the host's own encoding, stored and compared as text). `order` is computed once: pinned by rank first, then the latest of the top message's and the draft's date (newest first), then the chat id; `ChatSummary.compare` sorts by it. |
| `MessagePreview`, `MessagePreviewKind`, `MessagePreviewThumb` | What a chat list row shows of a message before it is put in words: its kind (words, photo, video, GIF, sticker, file, voice, round video, music, mixed media, location, contact, poll, service), an album's count, its words as one line (blanks folded, cut at 150, inline entities kept, block ones dropped), up to three thumbs (each with its item's descriptor, so a row draws it before its chat opens; a sticker has none: it is named by its emoji), a file's name, a sticker's emoji. `MessagePreview.of(body, media:, describe:)` builds it; `ChatTopMessage.preview` carries it. |
| `MessagePreviewPolicy`, `MessagePreviewForm` | How a chat list row and a reply show a voice message, a round video or a song: the order of a song's names, thumbs, glyphs, where a caption stands; one preset per platform, or a host's own form. |
| `ContentOpened`, `ContentOpenedPolicy` | Turns a play on this device into a message's content opened flag: at which moment it counts, whether it shows before the server confirms, whether copies of the media go with it; one preset per platform, or a host's own. |
| `Transcription`, `TranscriptionState`, `TranscriptionAccess`, `TranscriptionBoard` | The text of a voice message or a round video: a seam the host backs with its recogniser and its access rules, one watchable state per item (a model that downloads, text so far, done in a language, a typed failure), and the board that keeps the seam's rules for an implementation. |
| `TranscriptionPolicy` | Which items have the transcribe button, what the host's answers look like on it, what a tap does, how an empty transcript shows; one preset per platform, or a host's own. |
| `SyncSource`, `ChatListPage`, `SyncUnreachable` | The server side of account sync: `state`, `difference`, the chat list by pages (an opaque `PageToken`) and by id, and the live feed (`listen` with a batch callback and a resubscribe callback; the returned function stops it). Transport failures throw `SyncUnreachable`. |
| `SyncStore`, `SyncApplication` | The device side, the account cache: the sync state, the chat list in order, and the `MessageCache` of the same storage (`messages`). `apply` writes one `SyncApplication` (messages put and deleted per chat, reactions of messages held, summaries upserted, chats removed, the new state) in one transaction; `reset` drops all of it. The application's constructor rejects a write that contradicts itself. |
| `SyncEngine`, `SyncPhase`, `SyncTrigger`, `SyncPolicy`, `SyncOp` | Keeps the account cache equal to the server's from the update log. Each live batch is applied when it fits, dropped as a duplicate, or held past a gap for the policy's gap wait (1 s) before a difference. The difference runs one at a time (batches during it wait and are placed against the new cursor; triggers during it fold into one more), applies slices, and on too long reloads the chat list's first page, keeps every row, tells open chats and runs each cached chat's `MessageCatchUp`. Triggers: `launched` (the first difference carries the launch cutoff, 5000 on Wi-Fi or 1000), `foregroundChanged` (on mobile the engine pauses after 5 s in the background and asks on the way back), `reconnected` (also the feed's resubscribe), `pushed`, the gap wait, `followChat` of a chat whose own catch-up is owed. A sealed phase (`idle`, `holding`, `catchingUp`, `paused`, `failed`) as a `ValueListenable`; `catchingUp` holds a `ConnectionMonitor` catch-up (Updating). A refusal, a bad answer or a store failure goes `failed` and retries after a wait that doubles up to 64 s. Followers hear only committed writes: `followCommits` (`SyncCommit`), `followChat` (`SyncChatChanges`), `followEchoes` (`SyncEcho`, the outbox's sends confirmed). The state × trigger table is in the class doc. |
| `ConnectionMonitor`, `ConnectionStatus`, `ConnectionGrace`, `ShownConnectionStatus`, `TransportLink`, `LinkProbePolicy` | The app's connection status (waiting for network, connecting, updating, online) from the device's network, each link to a server and each catch-up, and what a header shows of it after the platform's grace. A `TransportLink` reads a link from its transport's own evidence, not the device's network flag: a request left unanswered takes it down (connecting while the device still reports a network), any answer brings it up, and while it is down a probe of the owner's runs after 1 s, doubling to 16 s; the network coming back probes at once. |
| `ChatList`, `ChatListPatch` | The chat list, headless: every `ChatSummary` in `ChatOrder`, read from the store before any network (`load`), kept current by the engine's commits, paged from the server (`loadMore`, a chat already listed is kept) and filtered per folder (`folder`). `ChatListPatch` is the rule per update kind (the engine computes every stored summary with it); a chat an update names that the list lacks is fetched by id, never invented. |
| `Reaction`, `MessageReactions`, `ReactionCount`, `Reactor` | A reaction is a unicode emoji or a custom emoji (`Reaction.emoji`, `Reaction.custom`; `key` and `Reaction.ofKey` to and from its `ContentKey`). `MessageReactions` is one message's whole picture as the server gives it: counts in its order, the user's own by `chosenOrder`, up to three recent reactors (newest last), whether the list may be read. `CachedMessage.reactions` holds it beside the body. |
| `EffectiveReactions` | The picture with the user's pending set laid over it; the picture itself is never rewritten. |
| `ReactionTap`, `ReactionTrigger`, `ReactionLimits`, `ReactionsMode`, `ReactionDenial` | The one rule for what naming a reaction does, whatever named it (a chip, a pick, the quick reaction): the user's whole new set, a denial, or nothing. |
| `ReactionChipOrder`, `ReactionStripOrder` | The order of a message's chips and of the strip above its menu, as pure functions. |
| `ReactionSetCodec`, `MessageReactionsCodec` | The user's set (an action journal) and the whole picture (a cache column) as bytes. A reaction form of a later build is left out; anything malformed throws a `FormatException`. |
| `ReactionSet`, `ReactorsSource`, `UnreadReactionsSource` | The host's reaction emoji with their content per `ReactionRole`; who reacted, page by page; the oldest message with an unread reaction. Not reaching the server throws `ReactionsUnreachable`. |

## Testing

`package:content_model/testing.dart` is opt-in: production code never imports
it and `content_model.dart` never exports it (`scripts/check` enforces both).

| Seam | Fake | Contract suite |
| --- | --- | --- |
| `KeyValueStore` | `FakeKeyValueStore` (in memory, `failure` switch) | `KeyValueStoreContract.run` |
| `RecentsStore` | `FakeRecentsStore` | `RecentsStoreContract.run` |
| `PreferenceStore` | `FakePreferenceStore` | `PreferenceStoreContract.run` |
| `CollectionSource` | `FakeCollectionSource` (scripted `FakePages`, pausable, failure switches) | `CollectionSourceContract.run` |
| `SearchSource` | `FakeSearchSource` | `SearchSourceContract.run` |
| `KeywordSource` | `FakeKeywordSource` | `KeywordSourceContract.run` |
| `GlyphSupport` | `FakeGlyphSupport` | `GlyphSupportContract.run` |
| `ContentResolver` | `FakeContentResolver` (records batches) | `ContentResolverContract.run` |
| `LinkPreviewResolver` | `FakeLinkPreviewResolver` (scripted answers per candidate list, completes on `completeAll`, records calls and cancels, `failure`) | `LinkPreviewResolverContract.run` |
| `PackSource` | `FakePackSource` (scripted packs, `gate`, `failure`, `publish`, fetch counts) | `PackSourceContract.run` |
| `ContentLibrary` | `FakeContentLibrary` (created at once, records commits, `failure`) | `ContentLibraryContract.run` |
| `LibraryStorage` | `FakeLibraryStorage` (records edits, `gate`, `failure`) | `LibraryStorageContract.run` |
| `MessageCache` | `FakeMessageCache` (`failure`, read and write counts, the complete spans) | `MessageCacheContract.run` |
| `SyncSource` | `FakeSyncSource` (an in-memory update log: `append` with or without live delivery, `deliver` any batch, `resubscribe`, slices, `purge` horizon, `tooLongPast` cutoff, a chat list, `gate`, `unreachable`, `failure`, the difference requests) | `SyncSourceContract.run` over a `SyncSourceHarness` (the source, a way to make a change, a chat the user is not in) |
| `SyncStore` | `FakeSyncStore` (over a `FakeMessageCache`; `gate`, `failure`, the applications committed) | `SyncStoreContract.run` |
| `ContentOpenedReport` | `FakeContentOpenedReport` (delivers while `online`, `failure`, the calls kept) | `ContentOpenedReportContract.run` over a `ContentOpenedReportHarness` |
| `Transcription` | `FakeTranscription` (the test is the recogniser: `download`, `hear`, `fail`, `setAccess`, `refusals`, the requests and their `languages`) | `TranscriptionContract.run` over a `TranscriptionHarness` |
| `ReactionSet` | `FakeReactionSet` (given emoji and content, so every fallback can be played) | `ReactionSetContract.run` over a `ReactionSetHarness` |
| `ReactorsSource` | `FakeReactorsSource` (a list per message, `pause`, `unreachable`, `failure`, the requests) | `ReactorsSourceContract.run` over a `ReactorsSourceHarness` |
| `UnreadReactionsSource` | `FakeUnreadReactionsSource` (unread messages per chat, `unreachable`, `failure`, the requests) | `UnreadReactionsSourceContract.run` over an `UnreadReactionsSourceHarness` |

`RecordingDiagnostics` records every `ChatEvent` and finds them by category,
operation or correlation id; `RecordingDiagnostics.install()` makes it
`ChatDiagnostics.current` for one test and puts the previous policy back in
the test's tear-down, pass or fail. `isChatEvent` matches one event by the
parts given.

A contract suite takes a factory for the implementation under test. The
suites for sources and resolvers also take a small harness that names facts
about the content only the implementation knows (an id with two pages, a key
it cannot resolve) and, where a backend can be made to fail, a switch for it.
Run the suite from the implementation's own test file:

```dart
void main() {
  KeyValueStoreContract.run(MyPlatformKeyValueStore.new);
}
```

## Host contract

| The host provides | The host must not |
| --- | --- |
| Keys for its content. A `document` or `external` id is an opaque string, unique per piece of content. | Put a kind in a key, or build a second key for the same content. Kind lives in the descriptor. |
| Descriptors where it already knows the facts. Unrecognised kinds and forms decode through `SemanticKind.fromValue` / `MediaForm.fromValue` to `unknown`. | Store "descriptor loaded" state on a list. A bare `CollectionItem` is the unresolved case. |
| Fetch credentials and provenance, kept on its side and keyed by `ContentKey`. | Expect this package to carry credentials, file references or other fetch data. |
| Titles as data (`CollectionMetadata.title`), in the source's own language. | Rely on a collection carrying an icon or a localized label. A page maps the `CollectionId` to those. |
| One `Collection` per change. A first-load failure is `failed`; later page trouble stays `loaded` with its `nextPageToken`. | Mutate items or variants: the lists are unmodifiable copies. |
| Entries whose variant keys are the exact sequences it sends, and tags for each. | Compute a variant by appending a modifier to the base, or fold FE0F spellings into one key. Keys compare exactly. |
| Implementations of the seams it needs: sources, a `ContentResolver`, a `KeyValueStore` adapter for its platform storage. Each seam's dartdoc states the contract to meet. | Reach a seam's implementation through a downcast, or let a seam throw for an expected condition. Missing data is null or an absent entry; a failed load is a `failed` state. |
| Its stores from `KeyValueRecentsStore.load` and `KeyValuePreferenceStore.load` over its `KeyValueStore`, awaited once at startup. | Try to use a store before `load` completes (there is no such store), or wrap `load` in a second layer of caching. |
| `ChatDiagnostics.current` set once at start: `onEvent` into its own journal or crash reporter, or `developer` while debugging. A callback that does not throw. | Pass a policy to a package (none takes one), or expect a package to write a log or a file itself. |
| A test for every implementation of a seam: the matching `...Contract.run` suite from `testing.dart`. | Ship a fake, or import `testing.dart`, from production code. |
| The decision that a pick counts: it calls `RecentsStore.record` on insert or send, with the `PickSource` it came from. | Record from inside a page, or record a pick made from search results. |
| Sticker and GIF use filed in the `ContentLibrary`: `LibraryEdit.addRecentSticker` when a sticker is sent, `LibraryEdit.saveGif` when a GIF is (the saved GIFs are the GIF recents). Emoji stay in the `RecentsStore`. | File stickers or GIFs in the `RecentsStore` as well: two lists of the same use disagree. |
| The library's limits (`LibraryLimits`: favourite stickers and saved GIFs are the host's), the undo window of each edit it applies, and the feedback around it (a bulletin with Undo calls `AppliedEdit.undo`). | Expect the library to show anything, or to commit a removal before its window ends. |
| A `PackId` on each descriptor of content published in a pack, and the pack's fetch credentials on its side, keyed by `PackId`. | Encode a pack in the content key, or ask the pack source for install state (the library answers it). |
| One `KeyValueStore` namespace per package, and a version on every value it writes. | Share a namespace between packages, or expect the store to migrate or interpret a value. |
| Disposal: whoever creates a notifier, source or store disposes it, once. A seam owner's `dispose` is idempotent; `ChangeNotifier.dispose` itself is not. | Signal from a consumer's side (only the owner type can), add a listener to a disposed owner (an assertion in debug builds), or dispose an owner from inside one of its own listeners. |
| Listeners that tolerate being called synchronously, inside the call that changed the state, and that read the owner for the new state. | Add the same function twice and expect one call (`package:listen` does not deduplicate: it is called twice and must be removed twice), or assume a signal carries a payload (a `Listenable` has none). |
| `Listenable.onError` set once, at startup, to report listener errors and not rethrow. This package never sets it. | Expect one throwing listener not to stop the rest: with the default `onError` (rethrow) the notification pass is aborted. |
| The message envelope and the draft record around `linkPreview` and `invertMedia`: `LinkPreviewWire.write` on the map it sends or stores, `readLinkPreview` and `readInvertMedia` with the message's id on the map it receives. | Write the composer's dismissal state into a sent message, or read a message without `linkPreview` as one to resolve (absent means no preview; a receive-time fallback is the host's own flag). |
| Links and mentions as entities, made where the user or the host decides what is a link (a pasted URL, a picked mention). | Expect `RichText` or the markdown helper to detect a bare URL or `@name`. Entity detection is host-invoked, not viewport paint (ADR 017); the helper writes and reads only what is already an entity or a markdown link. |
| Bare URLs, emails, `@name` and `#tag` made into entities by `EntityDetection.apply(text, policy)` when a message is sent or materialised, and taken back with `EntityDetection.strip` when it is loaded for edit. | Call it from a paint, a rebuild or a keystroke, or detect with one policy and strip with another. |
| The emoji-only decision: `EmojiOnlyText.of` when it materialises a message, plus the facts only it has (no media, the large-emoji setting, the chat permission). | Expect the viewport to re-detect, or the result to know about media or settings. There is no count cap and no dependency on `emoji_data`: the BMP emoji set is a constant checked against `emoji_data`'s catalogue by a test there. |
| Imports of `RichText` that avoid the Flutter widget of the same name: `hide RichText` on the widgets import, or `as model` here. | Import both unqualified in one file. |
| The `mention:` scheme read as a mention when it decodes a body, and its own targets for links. | Make a link whose target starts with `mention:`; the model rejects it. |
| Edits as `RichText` operations, passing the styled run to continue a style (equal kinds that touch merge). | Expect typing at the edge of a styled run to extend it, or edits inside a mention or inline content to keep it: the entity is removed. |

## Rich text and markdown

`RichText` is the neutral value a composer produces and a host stores, sends
and loads back for editing. It shares its name with Flutter's `RichText`
widget; the glossary term is _rich text_ and the name stays, so a host file
that needs both writes `import 'package:flutter/widgets.dart' hide RichText;`.

`package:content_model/markdown.dart` is the host helper between `RichText` and
a markdown body. It is a separate library, has no markdown dependency, and
follows the dialect of the viewport's markdown library (styles are toggles,
which lets styles overlap). `RichTextMarkdown` documents the mapping, the
escape rules and where that dialect falls short. Bodies stay markdown; nothing
here is called from a scroll or paint path.

## Decisions

- [Content identity and collection model](../../docs/adr/021-content-identity-and-collections.md)
- [Data layering](../../docs/adr/023-data-layering-and-persistence.md)
- [Testing policy](../../docs/adr/030-testing-policy.md)
- [Composer model](../../docs/adr/026-composer-model.md) (rich-text value and its home)
- [Host integration](../../docs/adr/029-host-integration.md) (the markdown helper)
- [Rich-text wire and persistence](../../docs/adr/034-rich-text-wire-and-persistence.md) (the link preview fields of a message and its draft)
- [Message media](../../docs/adr/047-message-media.md) (link preview model)
- [Diagnostics events](../../docs/adr/050-diagnostics-events.md)
- [Local message cache](../../docs/adr/051-local-message-cache.md)
- [Account sync](../../docs/adr/053-account-sync.md)
- [Message reactions](../../docs/adr/061-message-reactions.md)
- [Entity detection is host-invoked, not viewport paint](../../docs/adr/017-body-linkify-host-invoked.md)
