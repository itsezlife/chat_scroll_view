# chat_scroll_view example

A chat app over the `chat_scroll_view` packages: a chat list with folders and
an archive, chats with text, media and files, an outbox, account sync,
presence, notifications and settings, in Russian and English. It runs on an
in-process server by default, or on Supabase.

The code is meant to be taken into other apps. Its features read interfaces;
[Use your own server](#use-your-own-server) lists the ones to implement, and
[section 14 of the host guide](../docs/host-integration.md#14-taking-this-host-into-an-app)
gives the order and says which folders to keep.

```sh
# the in-process server: no network, no account
cd example
flutter run

# the local Supabase backend: started only for this source
./scripts/dev.sh   # from repo root
cd example
flutter run --dart-define-from-file=../config/development.supabase.json \
  --dart-define=CHAT_SOURCE=backend
```

## Layout

Three kinds of code, with imports going one way:

| Code | Where | May import |
| --- | --- | --- |
| The app's own | `lib/src/feature/`, `lib/src/common/` | packages, and the interfaces in `lib/src/backend/` itself |
| The servers | `lib/src/backend/fake/`, `lib/src/backend/supabase/` | those interfaces, and `lib/src/common/` |
| The lab: debug tools, traces, tuning | `lib/src/feature/lab/` | all of the app, and the in-process server |

`lib/src/feature/initialization/` builds one server and the lab, so it imports
both. `test/backend/backend_imports_test.dart` reads the import lines and holds
these rules:

- no other feature imports a server, and the initialization imports only the
  files its test lists;
- a server imports no feature and not the other server, the interfaces import
  neither, and `lib/src/common/` imports none of them;
- what the in-process server starts with (`lib/src/backend/fake/fixtures/`,
  `chat_server_seed.dart` and the chats' starting histories) is imported and
  named by that server alone, the lab included: the rest of the app asks for
  it. The one exception is the name of the default server's start,
  `BundledAccount`, in `InitializationEnvironment`.

A feature has up to four layers, `controller`, `data`, `model` and `widget`,
and `platform` where a conditional import picks a file. A feature that has
start-up work composes itself in `data/<feature>_composition.dart`.

| `lib/src/feature/` | Owns | Start reading at | What it needs |
| --- | --- | --- | --- |
| `initialization/` | the start, as ordered named steps; the container | `$initializeApp`, `Dependencies` | `AppConfig`, `InitializationEnvironment` |
| `app/` | the app widget, its scopes, the first page, opening a chat from a notification, the per-platform choices | `App`, `AppPlatformPolicy` | `Dependencies` (the one widget that reads it) |
| `account/` | the signed-in account: sync, presence, connection status | `Account`, `AccountComposition` | `AccountBackend`, the app database, `KeyValueStore` |
| `chat_list/` | the list, folders, archive, swipe and selection commands | `ChatListSession`, `ChatListScreen` | `ChatListDependencies` (among them `AccountCommands`) |
| `chat/` | one open chat: opening it, its session, commands, reading, search, screen | `ChatScope`, `ChatSession`, `ChatRepository` | `ChatDependencies`, `ChatSurfaces` |
| `message/` | what one row draws and how its body answers taps | `MessageBubble` | `MessageDelivery`, `MessageBodyContext`, `MessageMediaTaps`, `MessageTokens` |
| `message_menu/` | the message menu: its session, labels, icons and look | `MessageMenuSession` | `ChatActions`, `MessageMenuPolicy` |
| `composer/` | the composer and its panel, attach, link previews, drafts | `ComposerSession` | `ComposerDependencies`, `DraftStore`, `MentionDirectory`, `LinkPreviewResolver`, `SoftKeyboardPort` |
| `outbox/` | outgoing messages: the payload, the transfer engine, each chat's binding | `AppOutbox`, `OutboxChat` | `AccountMessages`, `AccountSession`, an `UploadTransport` |
| `media_viewer/` | a chat's messages as entries of the media viewer | `ChatMediaEntries` | the chat's messages |
| `media_save/` | saving, sharing and opening media and files | `ChatMediaSaves`, `DeviceFiles` | mpx's `MediaSaver`, `FileOpener` |
| `media_stack/` | the bytes store, decoders, asset cache and pipeline | `MediaStackComposition`, `MediaPipelineComposition` | `PlaybackTuning`, `MediaTrace` |
| `packs/` | what the panel lists: emoji, stickers, GIFs, installed packs, and the commands on them | `PacksComposition`, `PanelContent`, `LibraryActions` | `CollectionSource`, `SearchSource`, `PackSource` |
| `capabilities/` | the open chat's rights and content protection | `ChatCapabilitiesBinding` | the chat's `ChatRights`, live in `OpenedChat.rights` |
| `wallpaper/` | the chats' wallpaper | `AppWallpaper`, `AppWallpaperScope` | `WallpaperChoice` |
| `notifications/` | message notifications, the permission, their settings | `NotificationsComposition` | `PlatformNotifications`, `NotifySettingsServer` |
| `audio/` | who may sound or record; the short sounds and haptics; the one player with its bar, full player and floating round video; the recorder and its place in the composer; what is played once; the transcripts; the tones | `AudioComposition`, `PlaybackComposition`, `RecordingComposition`, `TranscriptionComposition`; `AppAudio`, `AppPlayback`, `AppRecording`, `AppTranscription` | `SoundPorts`, `ClipRecogniser` on a server |
| `speech/` | speech turned into text on the device: its engine and models, its settings and their page | `SpeechComposition`, `AppSpeech`, `SpeechSettingsPage` | `DeviceSpeechStarter` |
| `settings/` | the settings page and its row widgets | `SettingsPage` | `SettingsGroups`; a group left out hides its section |
| `contacts/` | the contacts page | `ContactsController` | `AccountCommands` |
| `diagnostics/` | the journal and the Logs screen | `DiagnosticsJournal`, `DiagnosticsPage` | `JournalStore` |
| `lab/` | everything a shipped build leaves out | `LabComposition` | the running app, as `LabDependencies` |

`lib/src/common/` holds what several features share: `config/` (the launch
flags), `router/` (`AppNavigator`, which opens one page or sheet per tap),
`storage/` (the database, `StoredSetting`), `theme/`, `l10n/` (the ARB files),
`model/` (`ChatId`, the message types, what is sent), `content/` (the
reactions the chats draw, and the seam a bundled pack is read through), `platform/`, `util/` and `widget/`.

## Launch flags

Every `--dart-define` of the app, read once at the start by `AppConfig`
(`lib/src/common/config/app_config.dart`). A value outside a flag's list
stops the start and names the flag. The config's test checks this table
against the comments there.

| Flag | What it sets |
| --- | --- |
| `CHAT_SOURCE` | Which messages the app opens: `comments`, `showcase`, `comments+showcase` (the default), `sizes`, or `backend` for the Supabase backend's chats. Over the comments each chat of the list ends with its own closing messages. |
| `START_AT` | The page the app starts on: `list` (the default) or `chat`. |
| `SUPABASE_URL` | The Supabase project's address; the local stack's by default. |
| `SUPABASE_PUBLISHABLE_KEY` | The Supabase project's publishable key. |
| `SUPABASE_ANON_KEY` | The legacy JWT anon key, read when there is no publishable key. |
| `DEMO_CHAT_ID` | The backend chat opened where none is named; 1 by default. |
| `MESSAGE_LENGTH_MAX` | The most code points of plain text a message may have; 4096 by default. |
| `CHAT_UPLOAD_SERVER` | The development upload server's address; without it uploads stay in the process. |
| `GIPHY_API_KEY` | The Giphy API key; without it the GIF page lists the saved GIFs alone. |
| `DEEPGRAM_SECRET` | The Deepgram key, a service that may write down voices and round videos where the user chose it; without it this device alone does. |
| `CHAT_CORPUS_DIR` | A directory of sticker pack folders, read from disk (desktop only). |
| `RESOLVE_HISTORY_LINK_PREVIEWS` | `true` looks up the links of received messages that came without a preview. |
| `WALLPAPER` | The chats' wallpaper: `mask` (the default), `softLight`, `freeform`, `linear`, `solid` or `none`. |
| `WALLPAPER_ARTWORK` | Where the wallpaper's pattern comes from: `bundled` (the default) or `downloaded`. |
| `GLASS_LITE` | `true` paints glass flat, as under a low-power mode. |
| `FRAME_TEXTURES` | `true` lets playing assets take platform textures (Android, iOS, macOS). |
| `LOTTIE_WORKERS` | The Lottie render isolates to start, 1 to 4; the device's default without it. |
| `EMOJI_ART_VERSION` | A fixed text in place of the system's emoji art version, to simulate an OS emoji update. |
| `DISK_CACHE` | `false` keeps every disk cache in memory, so each launch starts cold; on by default. |
| `LAB` | Whether the build carries the lab: its debug tools, and what the switches below turn on. On by default in a debug and a profile build and where one of them is set; `false` leaves its code out (a measured profile run passes it). |
| `SCROLL_LAB` | `true` mounts the scroll lab: its switches, the frame log and the pointer tape. |
| `PANEL_TRACE` | `true` logs the panel's signals, frame by frame. |
| `FRAME_COUNTER_GIFS` | `true` lists the frame counter clips first on the GIF page. |

## Where data comes from, and how it is read

People, chats, messages, rights, packs, reactions and files come through the
backend, account sync or the device's copy of them; no feature reads a list
that ships with the app. A member of a backend interface is one of three
things:

| It is | Its form | Who owns waiting and failing |
| --- | --- | --- |
| a request | asynchronous, with what a real API takes: the chat, a query, a page | the feature that asks: it has a state for loading, loaded and failed |
| a subscription | a stream or a listenable that moves as the server pushes | the last value stands until the next |
| the client's own state | synchronous | nobody: it is on the device, such as who is signed in |

What becomes a request shows the device's copy first, and nothing before the
first frame waits for a server. A person is known by id, never found by name.
A failure has two forms: a server that was not reached, which each interface
names with its own exception and which is worth asking again, and anything
else, which is a refusal. What the user sees of both:

| Asked for | The server is slow | Not reached | Refuses |
| --- | --- | --- | --- |
| a chat, as it opens | the device's copy after 250 ms, brought up to date when the answer comes; a progress ring without one | the device's copy; without one a page says the server is not available, with a retry | a page says the chat did not open, with a retry; a copy already shown stays |
| messages further on | placeholders | a tile in their place with a retry; asked again by itself, less and less often | the same |
| who is online, how many members are | the member line known without it, or none | the last answer stays; asked again when the chat is shown and at the next poll | the same |
| who reacted | placeholder rows | a line that says so; a tap asks again | the same |
| a notification setting | the change shows at once | the change stays and is sent when the server is reached or at the next launch | the server's setting comes back |

Packs and files have [their own table](#stickers-and-gifs-in-the-panel).

There is no required form for decoding. Each place that reads or writes data
is judged by four questions:

1. What is it, and how does it arrive: an object, text, bytes, chunks?
2. Whose is it: the app's own storage, its server, another service, a bundled
   file? That decides how much is checked and what a bad value means.
3. How large is it, and how often does it come?
4. Who else reads or writes this form, and is it on devices already?

`dart:convert` is looked at before anything is written by hand. What usually
follows:

| The data | Usually fits |
| --- | --- |
| kept or sent, read and written, with versions or several users | a value type and its own `Codec`, with the keys and defaults in one file |
| JSON as bytes | `json.fuse(utf8)`, with no text in between |
| the same mapping needed as an object and as text | the codec over the object, fused with `json` |
| chunks or lines | `stream.transform` with the decoders |
| one small read in one place | a pattern match on the spot |
| a server's answers | the generated DTOs, then an adapter to the app's types |

A bad value has a decided outcome (a default, the entry left out, a failure),
and what is on devices still decodes: a stored version changes only when its
form does.

Where the work runs is decided by its cost: small and rare work stays where it
is; large and rare work goes to a short isolate, decoding and mapping
together; work that keeps coming and shows in a frame gets one long-lived
isolate that keeps its converters. Measure before adding one, and note that on
the web `compute` runs on the same thread.

## Use your own server

`AccountBackend` (`lib/src/backend/backend.dart`) is everything the app asks
of a server. The start-up step "Connect the backend" builds one from
`CHAT_SOURCE`, and nothing else in the app reads that choice.

| Member | Type | What it answers |
| --- | --- | --- |
| `session` | `AccountSession` | who is signed in, and the sign-in |
| `sync` | `SyncSource` (`content_model`) | the account's update log: state, differences, the live feed. A chat's summary in it says which chat is the saved one and may carry the user's rights |
| `feed` | `ValueListenable<bool>?` | whether the live feed is up; null where it drops together with `link` |
| `presence` | `PresenceRemote`, a `PresenceSource` (`content_model`) | who types, who is online; takes the last-seen privacy |
| `history` | `ChatHistoryRemote` | spans of a chat's messages, where it ends, read marks, changes since a point |
| `messages` | `AccountMessages` | `chat_outbox`'s message, action and edit senders, and who numbers the rows (`OutboxNumbering`) |
| `commands` | `AccountCommands` | mute, pin, archive, delete, folders, contacts, drafts |
| `reactions` | `AccountReactions` | which reactions there are, who reacted to a message, the oldest reaction not seen, what the user may react with |
| `openedContent` | `OpenedContentServer` | takes which voices and round videos the user opened; the log tells it to the user's other devices and to the sender. Asked again after a lost answer, never after a refusal |
| `notifySettings` | `NotifySettingsServer` | notification settings per kind of chat; a change that did not reach it is sent again, a refused one is taken back |
| `push` | `AccountPush`: a `PushRegistry` (`content_model`) and a `PushTokenSource` | the device's push registration; nothing calls it yet |
| `uploads` | `UploadTransport` (`mpx_transfer`) | where media uploads go, unless `CHAT_UPLOAD_SERVER` names a server |
| `link` | `TransportLink` (`content_model`) | whether the server can be reached |
| `chats` | `AccountChats` | asked of one chat (`facts`): the member count, the slow mode, the documents its messages name, and the user's rights where its summary carries none |
| `mentions` | `MentionDirectory` | whom and which hashtags a message of one chat may name, a page at a time, and which users a pasted mention may be of |
| `library` | `AccountLibrary`: an `AccountPackList` (a `CollectionSource`), a `PackSource`, a `SearchSource` and a `ContentResolver` (`content_model`) | the packs the account has, any pack by its id, a search of their content, what a bare key is, and a file of a pack or a message by range |

`dispose()` lets go of the server.

Everything asked of the in-process server goes through its
`ChatServerRequests`, so any request can be slow, cut off or refused as a real
server's; `test/backend/fake/chat_server_requests_test.dart` has a case for
each kind, uploads among them. What the app holds itself is asked of nobody:
who is signed in, the device's copy of an open chat (`AccountMessages.openChat`
and its `OpenChatFeed`), and what the client knows of the server's API
(`takesMedia`, `keepsReadMarks`, `numbering`, `MentionDirectory.kinds`). One change of the
user's is no request either: a chat's draft (`AccountCommands.draft`) is on the
device first, and its row shows it with the server cut off too.

To add one, write the class, give `AppBackend` a value for it and add its case
to "Connect the backend" in
`lib/src/feature/initialization/data/initialize_dependencies.dart`. The tests
in `test/backend/` run over both servers here; add your class to them:
`account_messages_test.dart`, `account_commands_test.dart`,
`account_chats_test.dart`, `chat_history_remote_test.dart`,
`account_reactions_test.dart` (which reactions there are),
`opened_content_server_test.dart`,
`mention_directory_test.dart` and `account_library_test.dart`. For `sync`,
`presence`, `reactions` and `library`, `content_model/testing.dart` has
`SyncSourceContract`, `PresenceSourceContract`, `ReactorsSourceContract`,
`UnreadReactionsSourceContract`, `PackSourceContract`,
`CollectionSourceContract`, `SearchSourceContract` and
`ContentResolverContract`.

## What the Supabase backend lacks

| | In process | Supabase |
| --- | --- | --- |
| Media in a message | sent and stored | denied: it takes text alone, and the chat says so |
| Uploads | kept in the process | the same in-process stand-in |
| Recently sent files on the attach sheet's Files page | the chat's sent documents | none: its messages carry no media; the device's own files are listed |
| `@` and `#` suggestions | the two of a direct chat; of any other its members, then the other users the server knows; the tags used in the chat | none: neither token opens a panel, and a pasted mention is sent as the name it shows |
| Packs of stickers and custom emoji, and their files | the bundled demo packs, asked for like a real server's | the same packs once the project has the [content library](supabase/README.md#content-library): its migration, its seed and its files. Until then the panel lists what the device holds, the emoji, the local corpus and Giphy |
| The user's rights in a chat | set per chat, told with its summary | not in a summary; told for reactions alone (`get_reaction_rules`): a channel is read-only, everything else is allowed, files up to 2000 MB |
| Which reactions there are | a list in the server's order | the same list, with the [content library](supabase/README.md#content-library). Until then the last answer stays, and before any the message menu has no emoji strip where the chat allows all, the settings no quick reaction to choose, and a chip shows the emoji's glyph; a chat with a list of its own (`reactions_list`) offers that list |
| The saved chat | one | none |
| A group's or channel's member count | made up per chat | not told: the header says none |
| Documents a message names by id | two of the bundled files | none: the message shows the document's name |
| Whether a voice was listened to | a peer listens a while after reading; kept and told | kept and told once the project has the [opened content](supabase/README.md#opened-content) migration and the two functions are deployed; until then the device keeps what it is to tell. It carries no voices yet |
| Who wrote an imported message | the bundled discussion's authors | rows of the seeded discussion carry a `legacy_sender`; which of those names are the importing user is a list in `lib/src/backend/supabase/legacy_senders.dart` |
| A message from a peer while the app is away | the lab posts it | send it from another device |

Push is wired on neither ([Notifications](#notifications)).

## What the packages still lack

- `chat_outbox` and `content_model` each have a chat id type. The app's
  `ChatId` implements both, so the difference stays in one file,
  `lib/src/common/model/chat_id.dart`.

## What is not built

These controls exist and answer with a "Not built yet" notice (`NotBuilt`,
`lib/src/common/l10n/not_built.dart`): forward, reply, pin a message,
delete from the media viewer, share a picture or a video, copy an image, voice
messages on a device without a recorder, opening the Downloads folder, opening a linked page over the chat,
sending pasted media, and an emoji's effect on the other side.

Push notifications are declared and not wired; the Supabase backend has the
device RPCs, which nothing calls. See [Notifications](#notifications). The app shows only its dark theme: the light
token presets exist and have had no design review.

## Lottie stickers on the web

The Lottie stickers play on the web through a WebAssembly build of the native
library in a worker. The built files are not committed (where a host serves
them from is an open question); build them into `example/web/lottie/`, which
is gitignored, before `flutter build web`:

```sh
dart <mpx checkout>/packages/mpx_lottie/native/tool/build_web.dart --out example/web/lottie
```

This needs `cargo` and the Rust target `wasm32-unknown-unknown`; nothing is
installed for you. Without the folder the build still succeeds and the app
runs: it logs once that Lottie stickers are off and those stickers keep their
placeholder. Frames are kept in memory only on the web.

What has and has not run in a browser: see "Not run" under Web in
[host integration](../docs/host-integration.md).

## Pictures made in the editor

- **Settings, Profile**: a photo for the profile, with the whole editor or the
  crop alone.
- **Settings, Appearance**: a photo behind every chat, or the usual wallpaper
  again. A build with `WALLPAPER=none` shows neither.
- **The stickers page's button at the bottom**: a photo cut out by a tap, or by
  hand where the system finds no objects, sent as a sticker. It lives on this
  device, so the backend's chats do not offer it. With something moving on it,
  it is a video sticker where the build has mpx's animation encoder, and a still
  elsewhere, which the app says.

They stay across launches (`KeptEdits`); the files are in the edits' folder.

## Stickers and GIFs in the panel

What the panel lists:

- the emoji page: the emoji catalogue, then the installed packs of custom
  emoji (the animated emoji pack, not stickers);
- the stickers page: the favourite stickers ("Favorites", with a tab of
  their own), the recent stickers, then the installed sticker packs in the
  library's order (the local sticker corpus, a pack per folder, see "Local
  sticker corpus" below, and the packs of the account's server). With none
  of them it says
  "No stickers yet" (`PanelStrings.stickersEmpty`);
- the GIF page: the saved GIFs as its recents, then Giphy's trending and
  search (see "Giphy GIFs" below). Without a key it lists the saved GIFs
  alone, and with none either it says "No GIFs found"
  (`PanelStrings.gifsEmpty`).

The favourite and recent stickers and the saved GIFs are the content library
(ADR 044), kept in the key-value store under `library`, with the limits
without a subscription: 5 favourite stickers, 200 saved GIFs,
30 recent stickers of which the page shows 20. They are most recently used
first: a sent sticker becomes the first recent, a sent GIF the first saved
GIF, wherever it was found (search too). A favourite is not listed again
among the recents. The page lists what was sent since it last opened when it
opens again, not while it is open; a removal shows at once. Each sticker and
custom emoji names its pack (`ContentDescriptor.pack`), served by id from the
corpus, the device's copy or the server.

The packs are the server's (`AccountBackend.library`). `AccountPacks` asks for
the account's list and for each pack behind the start, and `HeldContent` keeps
the answers on the device (namespace `held_content`): the next launch shows
them before the first frame, whatever the server does. On a first launch the
stickers page shows a loading section until the server answers. A request that
failed is made again when the server is reached and as the panel opens; one
the server refused, as the panel opens alone. A key
of no pack held, a clip in a message for one, is asked for once and kept
(`KnownContent`).

A file (a sticker, a clip, a photo or a document of a message) is asked of the
server too, by its key and by range (`AccountLibrary.file`), and kept in the
bytes store (`LibraryFiles`): a second showing, a later launch, a save or an
open reads it there. The in-process server answers from the app bundle, which
is its storage.

| The server | A sticker, a clip, a photo | A file row, a save |
| --- | --- | --- |
| is slow | its preview or outline until it comes | the ring |
| is not reached | keeps the preview; asked again once the server is reached | the download button again |
| refuses, or has no such file | keeps the preview | the download button again |

A clip plays from the store while the rest of it is still downloaded.

The pages list the installed packs (`ContentLibrary.installedPacks`), not
every pack the app knows. The packs the account comes with (each corpus
folder, and those the server lists) are installed once, on the first run that
has them (`ShippedPacksSeed`, namespace `library_seed`): one
the user removes stays removed, and one that comes later is installed on the
next run. A tap on a pack's title opens its pack sheet (a bottom sheet
on a phone, a centred box on desktop); Add and Remove change the panel at
once, and a removal shows a bulletin with Undo for 2750 ms
(`lib/src/feature/packs/widget/chat_pack_sheets.dart`). In a sticker sheet a
tap or a hold opens the content preview, whose Send sends the sticker; in an
emoji sheet a tap inserts the emoji.

The chat opens the sheets too (`lib/src/feature/packs/data/chat_pack_targets.dart`):
a tap on a sticker message opens its pack's sticker sheet, whose stickers send
to the chat; a tap on a custom emoji, in text or alone, opens its pack's emoji
sheet, which shows a tapped emoji of the text large above it. The lone thumbs-up keeps its replay and interaction, and a GIF, a clip
or a sticker of no pack opens nothing. The menu of a message with custom
emoji ends with "This message contains emoji from ... pack." (one pack, by
its title) or "... from N Packs." (several, each once), which opens one emoji
sheet of them all (`lib/src/feature/message_menu/widget/message_contains_emoji_button.dart`).

The demo packs (animated emoji, Lottie, static and video stickers) and the MP4
clips and GIFs of no pack are what the in-process server starts with
(`lib/src/backend/fake/fixtures/bundled_packs.dart`). Tapping a sticker or GIF sends it as a message
and leaves the panel open; a sent sticker or GIF cannot be edited. Wiring:
`lib/src/feature/packs/data/packs_composition.dart` (the page sources) and
`lib/src/feature/composer/data/media_panel_pages.dart`.

## Giphy GIFs on the GIF page

With a Giphy API key the GIF page lists Giphy's trending GIFs (paged as you
scroll), gets a search field in the panel's bottom bar, and shows "Powered by
GIPHY" at the top of the list, as Giphy's terms ask. Without a key nothing is
sent anywhere: the page lists the recent GIFs alone (or says it has none),
has no search, and the app logs once that Giphy is off. Get a key from the
Giphy developer dashboard (developers.giphy.com, an API app).

```sh
flutter run --dart-define=GIPHY_API_KEY=<your key>
# or keep the key in a file that is not committed
# (`config/*.local.json` style, already your own habit) and:
flutter run --dart-define-from-file=<that file>   # {"GIPHY_API_KEY": "..."}
```

The key is read once, with the other launch flags, and handed to the Giphy
client; it is never logged and never part of an error message. Never commit
it. Clips play from Giphy's MP4 renditions through the video decoder, so
they need the native video library (see below); without it they keep their
placeholder.

A tapped GIF is sent as a lone document, `![title](document:giphy:<id>)`: the
message carries Giphy's id, not a URL. The chat draws it by asking Giphy for
that id (one batched request for the ids it does not know) and downloading
the file through the asset pipeline, so a message from the backend chat still
plays after a restart. The offline-only generated chat does not keep
messages. Saved GIFs are remembered by key, but are listed again only once
the session has seen the clip (after a restart, once it is in trending or a
search); a clip listed only among the saved GIFs stays out until then.

Offline or with a busy server the page shows "Couldn't load GIFs" with a
retry button under the saved GIFs; there are no demo clips beneath it.

## Chat rights

The app has one value of the user's rights in a chat (`AccountChatRights`):
what the chat's summary carries, else what `AccountChats.facts` said, else
nothing denied beside what the chat's kind does. The chat list reads it and
asks nothing. A change on the server reaches an open chat at once, as a new
summary; a group or a channel the user was taken out of leaves the list, and
the open chat stays with a bar that says so in place of the input row.

Each chat in the list resolves its own chat capabilities: the private chats
and "Design review" allow everything, the channels are read only, "Moderated
group" bans photos and videos until tomorrow, files and GIFs for everyone,
voice for good and stickers until a boost, and "Slow lane" sends once every 30
seconds. The composer, the attach picker and the large-emoji gate read that
one value; an attempted denied action shows a bulletin, a hint on Android and
iOS and a toast on desktop and the web. The lab's "Chat rights" tool opens a
sheet that flips any right live (text, each media kind, stickers, link
previews, the write access forms, slow mode and its pending send, protection,
tight limits). The changes land in the Logs screen as `capabilities` events.

Protection takes Copy, Forward and Save GIF out of the message menus and Copy
out of the selection bar and the text selection; a copy tried anyway (the copy
key) shows the denial. Turning it on keeps a message selection on Android and
iOS and clears one holding a protected message on desktop. Capture blocking
hides the window from captures on Android, macOS and Windows (`SecureWindow`);
on iOS, Linux and the web nothing can.

## Saving media

A message's photos, videos, GIFs and files save from the message menu (the
entry for the pressed item, or the whole album from the message), the
selection bar (Android, when every selected message holds only files) and the
viewer's overflow menu. Every save is one `saveContent` job on mpx's
`MediaSaver`, so content not downloaded yet is fetched first, with one
progress. The wiring is under `lib/src/feature/media_save/`.

The entry depends on the item's kind and the platform:

| Kind | Android | iOS | Desktop and web |
| --- | --- | --- | --- |
| Photo, video | gallery, in the `Chat Scroll View` folder | gallery | the system save dialog |
| GIF | Downloads | gallery, as an animated image | the system save dialog |
| File | Downloads | Downloads (Files, else the export picker) | the system save dialog |

On the web "the system save dialog" is the browser's save picker where it
has one (Chromium), else a download. The browser keeps the downloaded content
in its own storage and lends no file, so a save reads the whole content into
memory and hands it to the browser; content not cached yet is downloaded
once first. A saved item on the web reports no place, since the browser
confirms nothing, and dismissing the picker cancels the rest of the save.

The table is `ChatSaveEntries`, its rows in the app's language
(`ChatSaveStrings`, as the feedback is); a host builds its own value to
change it. A saved item is dated by the save, so the gallery lists it
with the newest items.
Protection removes every save entry live, from menus, the selection bar and
the open viewer; a save that still reaches the host is refused and reported
as a denied `save`. A burst of taps on the same entry starts one job (600 ms).

Feedback: a job still running after 250 ms opens a progress dialog with Cancel
(Back cancels too). A finished save shows a "saved to" bulletin that names the
destination, kind and count, with Downloads linked (the link answers that
opening the folder is not built). A failure shows a bulletin with its reason.
A cancelled save shows none. A save through the system dialog shows no
progress dialog and no saved bulletin.

The lab's "Saves" tool opens a panel that saves the bundled demo photo (held
in memory, which Apple writes to a temporary file for Photos) to the gallery,
Downloads and the save dialog, one button each, and shows each destination's
last outcome. The `save` events of the app and of mpx are in the Logs screen.

What the host declares (details in the `mpx_library` README):

| Platform | Declaration |
| --- | --- |
| Android | `WRITE_EXTERNAL_STORAGE` with `android:maxSdkVersion="28"` in the manifest |
| iOS | `NSPhotoLibraryAddUsageDescription`, and `UIFileSharingEnabled` with `LSSupportsOpeningDocumentsInPlace` so Downloads shows in Files |
| macOS | `NSPhotoLibraryAddUsageDescription`, and the sandbox entitlements `com.apple.security.personal-information.photos-library`, `com.apple.security.files.downloads.read-write` and, for the save panel, `com.apple.security.files.user-selected.read-write` |
| iOS, macOS builds | the `MPX_LIBRARY_SAVE` Swift condition on the `mpx_library` pod target, set in the `Podfile`'s `post_install`. Without it the gallery destination is unavailable and a gallery save fails |

`MPX_LIBRARY_SAVE` is a Swift compilation condition, not a `--dart-define`;
the Podfiles of `example/ios` and `example/macos` set it. A named gallery
album would also need `MPX_LIBRARY_PHOTOS` and read and write access on
Apple, so the example saves without one there.

## Disk caches

What the app fetches or renders is kept on disk between launches, as in a
shipped client, under the app's cache folder (`Context.getCacheDir` on
Android, the container's `Library/Caches` on iOS, the user cache folder on a
desktop). Giphy's stills and clips are in the bytes store's `http_bytes`
folder, the rendered Lottie frames in `media/lottie_frames`. The frame folder
counts against the store's `lottie_frames` quota, so one budget keeps both:
the store frees the least recently used files of the share or quota that runs
over, and asks the frame cache to free its own. The baked emoji glyph pages are not media and keep
their own cache in the system temp folder. The web keeps everything in
memory. `--dart-define=DISK_CACHE=false` turns them all off for a launch that
must start cold and leave no file: a test, a measured run, a recorded net
tape.

## App database

One SQLite database (`lib/src/common/storage/`): the app's key-value
values and the account cache's tables (messages, chat list, sync state),
which `account_cache_drift` ships as `account_cache.drift`. It is a file in the platform's application support
folder (not the cache folder: it holds the app's own values too), the
browser's storage on the web (through the files in `web/vendor/drift/`),
and in memory with `DISK_CACHE=false` and under tests. A schema change:
edit the `.drift` files and raise `schemaVersion`, then

```shell
dart run build_runner build
dart run drift_dev make-migrations
```

which writes the snapshot under `drift_schemas/app/`, the step helpers and
the migration test helpers under `test/drift/app/`; write the step (the
account cache's part inside `AccountCacheMigration.step`).

## Local sticker corpus (not in the repository)

A maintainer's local corpus of Lottie stickers (one folder per pack) can be
tried on the stickers page, one pack per folder. **The files belong to their
owner: they are never copied into the repository, tests, goldens or docs.**
`assets/sticker_corpus/` holds only a README and a `.gitignore` that
ignores everything else; the pubspec lists that folder, so a checkout without
the files builds and runs as before.

```sh
# copy the corpus into the git-ignored asset folder (every platform):
example/tool/link_corpus_assets.sh <corpus>
# rebuild: assets are bundled at build time

# or, on desktop only, read the folders in place:
flutter run --dart-define=CHAT_CORPUS_DIR=<corpus>
```

On Android and iOS use the first: no device file access or new dependency is
needed since the files ship inside the app bundle. See
`assets/sticker_corpus/README.md`.

## Video stickers, clips and GIFs on macOS

The "Demo video stickers" pack (WebM, MP4 and GIF; see
`assets/video_stickers/README.md`) plays through mpx's `mpx_video_decoder`,
whose build hook needs the FFmpeg prefix built by its
`native/recipe/build.sh`, found under the package's `native/.build/` (in the
pub cache's checkout of mpx) or at `MPX_VIDEO_FFMPEG_DIR` (macOS arm64 only so
far). Without it, or on another platform, the build still succeeds and the app
runs: it logs once that video stickers are off and those items keep their
placeholder. On the web the browser decodes the clips; see "On the web" in
[host integration](../docs/host-integration.md).

## Debug tools

The lab adds an open chat's debug tools under "Debug tools" in the chat
header's menu: Fake server, Outbox, Presence, Reactions, Chat
rights, Notifications and Saves. Those that drive the in-process server show
only on it. A debug and a profile build have the lab; `LAB=true` puts it in any build and
`LAB=false` leaves its code out.

## Outgoing messages and the outbox debug panel

A message goes through `chat_outbox`: a row at once, its job journaled by the
transfer engine, the account's server answering. On the in-process server the
rows carry the device's own ids (`LocalIds`), and each chat maps the server's
ids to them, so a message that failed to send stays where it is: later sends
go below it, Retry brings it back at the end, Delete removes it, and a restart
(with the app's key-value store) puts it back where it was. The host wiring is
under `lib/src/feature/outbox/`; the package's
[README](../packages/chat_outbox/README.md) says what each duty is.

The in-process server takes a script for its next answer in a chat, from the
lab's "Fake server" tool: a peer message during an upload, a peer the server
stored first (a conflict under server ids; here the peer lands below the sent
message), a rejection, a denial, a re-upload, a replay, a refused edit.

An edit goes through the outbox too (`ChatEdits`): the message shows the
new text at once, marked edited, with the clock until the server applies
it (about 0.7 s here; until the network comes back while the debug panel
cuts it, after a restart too). The message menu then offers Cancel editing,
which takes the text back; a refused edit takes it back and says so. A
message not sent yet is not edited. Its media is edited too (`ChatMediaEdit`):
replaced from the edit strip, or by a file pasted or dropped meanwhile, or
opened in the editor from the strip or the viewer, where "send as new" stands
beside Done. The backend chat edits its text alone, through its `edit_message`
function (see `supabase/README.md`).

The lab's "Outbox" tool opens the outbox debug panel. It reads
`outbox.debugSnapshot(chatId)` and the transfer engine's snapshot every 500
ms, and offers: kill the app in 3 s, cut the network, simulate a system
interruption, and the in-process transport's latency and failure switches. A
row in the tail opens the journal filtered to its message. Each action writes
a `debugAction` event before it acts, so the record survives a kill.

## Notifications

A message that arrives while its chat is not being read posts a
notification: the platform's, or the in-app banner on iOS with the app in
front ([ADR 058](../docs/adr/058-message-notifications.md)). The feature is
`lib/src/feature/notifications/`:

| Folder | Holds |
| --- | --- |
| `controller/` | the account's notifications, the app's sink (banner over platform), the permission's port, controller and prompt, the visible chat, the chats a tap asks to open |
| `data/` | the composition, the settings store and its server seam, the push registration and push notices |
| `model/` | the permission's access, the notice avatar's tokens |
| `platform/` | the device's and the browser's forks: the plugin's life, the sink, the permission, the user's answers |
| `widget/` | the first screen's prompt, the web's suggestion row, the settings sections |

A tapped notification or banner puts its chat in `ChatOpenRequests`; the
app's router (`ChatOpenRouter`, `lib/src/feature/app/controller/`) opens it.

**Push is not wired.** The app notifies only while its process runs.
`PushRegistration`, `PushNotices` and each backend's `PushRegistry` are
written and nothing in the app makes them; only the lab's notifications
sheet drives `PushNotices`. Wiring push needs:

- a `PushTokenSource` per platform over a push service and its
  configuration (both backends answer `NoPushTokens` today);
- a step that starts `PushRegistration` over the backend's `push` once the
  account is signed in, and unregisters the token at sign-out;
- a secure store for the install's payload key, shared with the iOS service
  extension;
- what shows a push while the app is stopped: a background handler with
  `PushNotices` on Android, a service extension on iOS.

### Their sounds

A kind of chats (the settings) and a chat (its header's menu) each have a
sound of their own: the default, none, or a tone. The choice and the tones the
user added are kept **on the device, for the account**: a tone is a file of
this device, so a choice that travelled to another one would name nothing
there. Another account's are dropped, files and all.

| | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- |
| The tones | the device's own, the added ones | the added ones | the added ones | none |
| A notification of the system | sounds as its channel; each chosen sound has a channel | "none" is silent, a tone sounds as the default | is silent: the app plays the sound itself, at the volume chosen | the same |
| A notice in the app | — | the tone | the tone | the default |

A tone is added from a file in the picker, or from a voice or a music file with
"Save for Notifications" in its message's menu. No sound is made while the
microphone records, nor, on macOS, while the screen is locked. On a desktop the
open chat notifies unless its newest message is on screen.

Not done: a tone of the user's own in an iOS notification (the system takes
other file types than these), a notice's vibration in Android's channels, and
taking away a channel no chat uses any more.
`integration_test/notice_tones_test.dart` finds the device's tones in the
picker on Android; it has not run yet.

## Short sounds and haptics

One sound arbiter (`AppAudio.arbiter`) says who may sound or record; the
video players file their claims with it. The chat's short sounds and haptics
go through the packages' cue door, which `AudioComposition` binds to mpx's
sample and haptic players behind the settings' two switches and the "in-chat
sounds" of the notification settings. A sent message ticks once the server has
it, in the chat on screen.

The samples in [`assets/cues/`](assets/cues/README.md) are **placeholders**,
four plain tones, one per sound slot. Replace the files, keep the names.

How a notice in the app vibrates is chosen beside the switches: the device's
way, short, long, or only while the ringer is silent.

The app's own moments (an emoji picked, a link held) are `ChatMoments`, rows
beside the packages' own. No haptic goes past the door and its switch.

## Voices, round videos and music

One player (`AppPlayback`) plays every chat's voices, round videos and music
and outlives the chat's screen: the bar under the headers, the full player, the
floating round video and the system's own controls all show it. A row plays
through its chat (`ChatPlayback`), which queues what comes next in it.

A message's file is the account's server's. `MessageSoundFiles` finds it by
what the message says it is: streamed on a device, read whole on the web. By
the rules of a phone and of a browser a voice plays once it is here whole; the
player asks for it where the device keeps its own content first, then the
transfer engine, which downloads it.

Holding the composer's button records (`AppRecording`), a tap on it switches
between a voice and a round video. A recording that waits is kept over a
restart where files are kept, not in a browser. The message carries how loud a
voice was and that it plays once, so any device draws its row without the file;
`PageRecordings` knows where a web page holds one. Another chat (a notice, the
bar) opens over a recording only once the user lets it go.

A voice or a round video opened here loses its mark at once; the server is told
by `OpenedContentReport`, which keeps the ids until it answered, over a restart
too. The message then says so on every device of the account, and to whoever
sent it: the mark on one's own voice stays until somebody heard it. One played
once is over by the same word; `SpentContent` keeps it over on this device,
for its account, until the server was told.

A message played once opens on its own surface. `ViewOnceDevice$Platform` keeps
the app's window out of captures meanwhile, through the same `SecureWindow` as a
protected chat: the window comes back once neither wants it hidden.

| Platform | While it is open |
| --- | --- |
| Android | no screenshot is taken, a recording is blank |
| macOS, Windows | the window is left out of captures (black before Windows 10 2004); whether every capture tool minds it is the system's |
| iOS | nothing hides it: it does not open while the screen is recorded, and in a chat with one person a screenshot, or a recording that begins, closes it |
| Linux, the web | nothing; on the web it does not open |

The device tells no volume and does not keep the screen on.

The demo server's voices, music and round videos are computed tones and shapes
([`assets/sounds/`](assets/sounds/README.md)).

What the host declares (details in the `mpx_player` README):

| Platform | Declaration |
| --- | --- |
| Android | the service `dev.mpx.player.MpxPlaybackService` of the type `mediaPlayback`, `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_MEDIA_PLAYBACK`; `MODIFY_AUDIO_SETTINGS` up to API 30 for a wireless headset's link, `WAKE_LOCK` for the dark screen at the ear |
| iOS | `audio` in `UIBackgroundModes` |
| iOS, macOS | `NSMicrophoneUsageDescription` and `NSCameraUsageDescription`, their Russian texts in `ru.lproj/InfoPlist.strings`; on macOS the sandbox's `device.audio-input` and `device.camera` |
| Windows, Linux | nothing in a plain build. A Flatpak needs `--own-name=org.mpris.MediaPlayer2.dev.itsezlife.chat`, a Snap the `mpris` slot; the desktop shows the app's icon once a `dev.itsezlife.chat.desktop` is installed |

A player that goes on after the app was swiped away needs a Flutter engine of
the app's own, which the example does not keep. On Windows a click on the
system's entry opens the message but does not bring the window forward.

Raising the phone in a chat plays the first voice you have not heard or records
one; its two switches are in the settings (Android listens by default and does
not record; an iPhone has one switch for both). A volume key starts the round
video on screen.

`integration_test/chat_audio_test.dart` plays one of each on a device, muted,
and records a voice of silence, so that nobody is asked for the microphone.
On a phone it takes the installed app's place, and its data with it.

#### Words while you speak

A voice is written down on the device while it is recorded (`RecordingSpeech`,
over the live recogniser of `mpx_speech`'s `DeviceSpeech`). Its words can go as a message in
its place. Where a chat lets you write but send no voice, the button dictates:
the words go into the field.
The demo chat "Moderated group" is such a chat, and *Chat rights* in a chat's
debug menu makes any other one.

- The switch is *Text while recording* in the speech settings; it counts from
  the next recording on.
- The likely languages are the keyboards', then the app's and the device's
  (`LikelyLanguages`). Only the live words use the keyboards': on iOS that list
  may not leave the device, so a language known from it alone is never fetched
  unasked.
- A chat that was closed gets its dictated words at the end of its draft
  (`LeftChatTexts`). Words that were to go as a message still do, by the rights
  the chat has then (`ClosedChatRights`); refused, they are in the draft too.
- Words that come before an opened chat has read its draft wait for it, and go
  behind it.
- A recording never waits for the engine: one begun before the engine is known
  has no words.

### Transcripts

A voice and a round video have a button that opens their words
(`AppTranscription`, over `chat_ui`'s `ClipTranscription`). They are written
down **on this device**: no key is needed, and nothing is sent. The first one
fetches the models of its language, some tens of megabytes, from a public
repository; after that it works without a network.

`AppSpeech` is what the user set, over one `DeviceSpeech` of `mpx_speech`: the
engine, its models and the recogniser over both. `DeviceSpeechStart` gives it
what the app knows of the device. It is made at the start and looked at behind
the first frame. A build without the engine's library runs, and shows no
button.

- The models are in the folder `speech-models` of the app's own files, or a
  cache of the browser's. No backup holds them: the Android rules and the Apple
  runners name that folder.
- What is heard goes on when its chat is closed.
- What was heard is kept on this device by the recording, the 200 newest, so a
  restart or a forwarded copy asks for nothing. It is one record of the
  key-value store rather than a table: a cache this small needs no schema.
  Another account's are dropped; a deleted message's stay until newer ones push
  them out. The words of what is played once are not kept.

With `DEEPGRAM_SECRET` a build also has a service to ask, Deepgram: **the audio
of a message then leaves the device for a third party**. That takes the server
chosen in the settings; without one the device alone is asked, as it is before anyone chose. The
request says the audio is not to be kept for training.

**A key inside a client is for this example only.** Whoever has the app has the
key. A product sends the recording to its own server, which holds the key and
asks the service: a `ClipRecogniser` like `ClipRecogniser$Deepgram` is the one
class to write for that.

| What the service answered | `SpeechFailure` |
| --- | --- |
| no network, no answer in two minutes, it is down | `unreachable` |
| too many requests | `tooMany` |
| the file is too large, or took too long to hear | `tooLong` |
| the key is refused, the balance is spent, the file does not read | `failed` |

#### Languages on the device

*Settings › Speech to text* lists the languages that can be written down on the
device (`SpeechModelStore` of `mpx_speech`, in `speech-models/` beside the app's
own files). They come from Hugging Face, which sees the address: with a tap here,
or with the first recording in a language, by the rules of the platform
(`DeviceSpeechPolicy`) and only on the networks where the app's media policy lets
files come by themselves. Elsewhere the recording opens this page. An iPhone and
a browser take the tap on a voice's button for the asking itself. With `DEEPGRAM_SECRET` the page also has the choice
between the device and the server.

`integration_test/transcripts_test.dart` transcribes a voice and a round video
on a device, with the engine itself. Give it speech a machine made.

## Account sync on the demo chats

The demo chats follow account sync (`SyncEngine`, ADR 053) with no hosted
backend: every change the in-process server makes (a message stored, edited,
deleted, read by a peer or by the user) is written to an update log
(`SyncSource$Fake`, under `lib/src/backend/fake/`), which the engine
follows over the app database's account cache. The chat list rows show each
chat's newest message and the server's unread count; an open chat takes new
messages, deletes, reads from elsewhere and the second check from the
engine; the page-down counter shows the server's unread count. The app's
visibility is the engine's foreground, and the server's link coming back is
the live feed's resubscribe; while the engine catches up the header reads
Updating.

The outbox debug panel's "Account sync" section shows the cursor and the
engine's phase, and arms "Peer posts 5 while away": at the app's next trip
to the background the live feed is lost and a peer posts into the chats one
after another; back in the app, the list and the open chat catch up from
the log. With the network cut in the same panel the peer posts at once.

"Silence the server" in the same panel keeps the device's network and stops
the in-process server answering, as a network that is up but carries nothing: the
header reads Connecting (never Waiting for network), the server's link is
probed after 1 s, doubling to 16 s, and the first probe after the switch is
turned off finds it again. The network cut, by contrast, reads as no
network.

The chat list is `chat_ui`'s skin (`ChatListView` over a
`ChatListController`) over the engine's chat list: the rows move as the
order changes, and the mark of the user's own top message is the outbox's
clock or failed mark while it holds an unsent message of the chat, else one
check or two by the others' read mark. A run without account sync (the tests'
default) has no chat list and starts in the chat.

## Account sync on the backend

Over Supabase the engine follows the backend's update log
instead (`SyncSource$Supabase`, under `lib/src/backend/supabase/`):
the account sync Edge Functions (`get_state`, `get_difference`,
`load_dialogs`, `get_peer_dialogs`) and the Realtime inserts of
`public.user_updates` for the signed-in user. The first launch signs in
anonymously and calls `join_demo` as the demo's user 1 (a new guest user
when another device holds it); the user id is kept, so later launches need
no request to know it. The chat list is the backend's chats; a row opens
that chat (`backend.<id>`), which sends, edits and deletes through the older
chat functions as that same user and moves its read mark with the RPC
`read_history`. The feed's link is the connection status's; after it comes
back, on the return to the foreground, and at launch (5000 updates at most
on Wi-Fi, 1000 otherwise, else the chat list's first page is reloaded) the
engine asks `get_difference`. When the log answers too long, each cached
chat catches up on its own (`changes_since`). The account cache remembers
whose log filled it: switching between the demo chats and the backend, or
to another backend user, drops it once.

Uploads go to an in-process transport by default. To send them over the
network to the development upload server, run `dart run tool/upload_server.dart` in
mpx's `packages/mpx/example` on a computer on the same network, then launch
with its address:

```sh
flutter run --dart-define=CHAT_UPLOAD_SERVER=http://<host>:8090
```

The define is read at launch: the engine's transports are fixed when it
opens. Without it nothing changes.
