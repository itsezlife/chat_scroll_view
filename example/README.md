# chat_scroll_view example

Demo chat app for the `chat_scroll_view` package: composer, selection, new-message
pill, and either the offline comments dataset or the local Supabase backend.

```sh
# the offline comments dataset
cd example
flutter run

# the local Supabase backend: started only for this source
./scripts/dev.sh   # from repo root
cd example
flutter run --dart-define-from-file=../config/development.supabase.json \
  --dart-define=CHAT_SOURCE=backend
```

## Launch flags

Every `--dart-define` of the app, read once at the start by `AppConfig`
(`lib/src/common/config/app_config.dart`). A value outside a flag's list
stops the start and names the flag. The config's test checks this table
against the comments there.

| Flag | What it sets |
| --- | --- |
| `CHAT_SOURCE` | Which messages the app opens: `comments`, `showcase`, `comments+showcase` (the default), `sizes`, or `backend` for the Supabase backend's chats. |
| `START_AT` | The page the app starts on: `list` (the default) or `chat`. |
| `SUPABASE_URL` | The Supabase project's address; the local stack's by default. |
| `SUPABASE_PUBLISHABLE_KEY` | The Supabase project's publishable key. |
| `SUPABASE_ANON_KEY` | The legacy JWT anon key, read when there is no publishable key. |
| `DEMO_CHAT_ID` | The backend chat opened where none is named; 1 by default. |
| `MESSAGE_LENGTH_MAX` | The most code points of plain text a message may have; 4096 by default. |
| `CHAT_UPLOAD_SERVER` | The development upload server's address; without it uploads stay in the process. |
| `GIPHY_API_KEY` | The Giphy API key; without it the GIF page lists the saved GIFs alone. |
| `CHAT_CORPUS_DIR` | A directory of sticker pack folders, read from disk (desktop only). |
| `RESOLVE_HISTORY_LINK_PREVIEWS` | `true` looks up the links of received messages that came without a preview. |
| `WALLPAPER` | The chats' wallpaper: `mask` (the default), `softLight`, `freeform`, `linear`, `solid` or `none`. |
| `WALLPAPER_ARTWORK` | Where the wallpaper's pattern comes from: `bundled` (the default) or `downloaded`. |
| `GLASS_LITE` | `true` paints glass flat, as under a low-power mode. |
| `FRAME_TEXTURES` | `true` lets playing assets take platform textures (Android, iOS, macOS). |
| `LOTTIE_WORKERS` | The Lottie render isolates to start, 1 to 4; the device's default without it. |
| `EMOJI_ART_VERSION` | A fixed text in place of the system's emoji art version, to simulate an OS emoji update. |
| `DISK_CACHE` | `false` keeps every disk cache in memory, so each launch starts cold; on by default. |
| `LAB` | Whether the build carries the lab: its debug tools, and what the switches below turn on. On by default in a debug build and where one of them is set; `false` leaves its code out. |
| `SCROLL_LAB` | `true` mounts the scroll lab: its switches, the frame log and the pointer tape. |
| `PANEL_TRACE` | `true` logs the panel's signals, frame by frame. |
| `FRAME_COUNTER_GIFS` | `true` lists the frame counter clips first on the GIF page. |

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

## Stickers and GIFs in the panel

The panel lists only real content:

- the emoji page: the emoji catalogue, then the installed packs of custom
  emoji (the animated emoji pack, not stickers);
- the stickers page: the favourite stickers ("Избранные", with a tab of
  their own), the recent stickers, then the installed sticker packs in the
  library's order (the local sticker corpus, a pack per folder; see "Local
  sticker corpus" below). Without the corpus (a fresh checkout, CI) it
  lists the favourites and the recents alone, and with neither it says
  "Стикеров пока нет" (`PanelStrings.stickersEmpty`);
- the GIF page: the saved GIFs as its recents, then Giphy's trending and
  search (see "Giphy GIFs" below). Without a key it lists the saved GIFs
  alone, and with none either it says "GIF не найдены"
  (`PanelStrings.gifsEmpty`).

The favourite and recent stickers and the saved GIFs are the content library
(ADR 044), kept in the key-value store under `library`, with the limits
without a subscription: 5 favourite stickers, 200 saved GIFs,
30 recent stickers of which the page shows 20. They are most recently used
first: a sent sticker becomes the first recent, a sent GIF the first saved
GIF, wherever it was found (search too). A favourite is not listed again
among the recents. The page lists what was sent since it last opened when it
opens again, not while it is open; a removal shows at once. Nothing in the
example favourites a sticker yet: the content preview will. Each sticker and
custom emoji names its pack (`ContentDescriptor.pack`), which the services'
pack source serves by id from the bundled packs and the corpus.

The pages list the installed packs (`ContentLibrary.installedPacks`), not
every pack the app knows. The packs the app ships (each corpus folder, the
bundled demo sticker packs, the animated emoji) are installed once, on the
first run that ships them (`ShippedPacksSeed`, namespace `library_seed`): one
the user removes stays removed, and a pack shipped later (a corpus folder, or
the demo packs on an install from before them) is installed on the next run. A tap on a pack's title opens its pack sheet (a bottom sheet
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
sheet of them all (`lib/src/feature/message_menu/widget/message_emoji_packs.dart`).

The bundled demo packs (Lottie, static and video stickers, MP4 clips and
GIFs) are not installed and so are on no panel page: they stay in the app for the showcase
chat, which shows every one of them, and one already among the recents, the
favourites or the saved GIFs stays listed there. Tapping a sticker or GIF sends it as a message
and leaves the panel open; a sent sticker or GIF cannot be edited. Wiring:
`lib/src/feature/packs/data/packs_composition.dart` (the page sources) and
`lib/src/feature/composer/widget/media_panel_pages.dart`.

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

Each chat in the list resolves its own chat capabilities: the private chats
and "Design review" allow everything, the channels are read only, "Moderated
group" bans photos and videos until tomorrow, files and GIFs for everyone,
voice for good and stickers until a boost, and "Slow lane" sends once every
30 seconds. The composer, the attach picker and the large-emoji gate read
that one value; an attempted denied action shows a bulletin, a hint on
Android and iOS and a toast on desktop and the web. In a debug build the
shield button at the chat's top right opens a sheet that flips any right
live (text, each media kind, stickers, link previews, the write access
forms, slow mode and its pending send, protection, tight limits). The
changes land in the Logs screen as `capabilities` events.

Protection takes Copy, Forward and Save GIF out of the message menus and
Copy out of the selection bar and the text selection; a copy tried anyway
(the copy key) shows the denial. Turning it on keeps a message selection on
Android and iOS and clears one holding a protected message on desktop.
Capture blocking sets the window's secure flag on Android and macOS; iOS,
Windows, Linux and the web have none the demo sets.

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

The table is `ChatSaveEntries`, its rows in the demo's language
(`ChatSaveStrings`, as the feedback is); a host builds its own value to
change it. A saved item is dated by the save, so the gallery lists it
with the newest items.
Protection removes every save entry live, from menus, the selection bar and
the open viewer; a save that still reaches the host is refused and reported
as a denied `save`. A burst of taps on the same entry starts one job (600 ms).

Feedback: a job still running after 250 ms opens a progress dialog with
Cancel (Back cancels too). A finished save shows a "saved to" bulletin that
names the destination, kind and count, with Downloads linked (the demo shows a
notice, since it cannot open a folder). A failure shows a bulletin with its
reason. A cancelled save shows none. A save through the system dialog shows
no progress dialog and no saved bulletin.

In a debug build the chat's top chrome has a "Save debug" button. The panel
saves the bundled demo photo (held in memory, which Apple writes to a
temporary file for Photos) to the gallery, Downloads and the save dialog, one
button each, and shows each destination's last outcome. The `save` events
of the app and of mpx are in the Logs screen.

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
pub cache's checkout of mpx) or at `MPX_VIDEO_FFMPEG_DIR` (macOS arm64 only
so far).
Without it, or on another platform, the build still succeeds and the app
runs: it logs once that video stickers are off and those items keep their
placeholder. The web does not play video yet.

## Outgoing messages and the outbox debug panel

A message sent in the demo goes through `chat_outbox`: a row at once, its job
journaled by the transfer engine, a fake server answering. The rows carry
the demo's own ids (`LocalIds`), and each chat maps the server's ids to them,
so a message that failed to send stays where it is: later sends go below it,
Retry brings it back at the end, Delete removes it, and a restart (with the
app's key-value store) puts it back where it was. The host wiring is under
`lib/src/feature/outbox/`; the package's
[README](../packages/chat_outbox/README.md) says what each duty is.

The demo server scripts its next answer per chat from the script sheet in the
chat's debug chrome: a peer message during an upload, a peer the server
stored first (a conflict under server ids; here the peer lands below the
sent message), a rejection, a denial, a re-upload, a replay, a refused edit.

An edit goes through the outbox too (`ChatEdits`): the message shows the
new text at once, marked edited, with the clock until the server applies
it (about 0.7 s here; until the network comes back while the debug panel
cuts it, after a restart too). The message menu then offers Cancel editing,
which takes the text back; a refused edit takes it back and says so. A
message not sent yet is not edited. The backend chat
edits through its `edit_message` function (see `supabase/README.md`).

In a debug build, the chat's top chrome also opens the outbox debug panel. It
reads `outbox.debugSnapshot(chatId)` and the transfer engine's snapshot every
500 ms, and offers: kill the app in 3 s, cut the network, simulate a system
interruption, and the in-process transport's latency and failure switches. A
row in the tail opens the journal filtered to its message. Each action writes
a `debugAction` event before it acts, so the record survives a kill.

## The backend

The app runs on one of two servers, picked by `CHAT_SOURCE`: the in-process
one (the default) or Supabase (`CHAT_SOURCE=backend`). The step "Connect the
backend" reads the choice and builds an `AccountBackend`
(`lib/src/backend/backend.dart`): the session, the update log, presence, the
chats' history, the senders, the account's commands (chat state, filters,
contacts, drafts), the notification settings, push, uploads and the server's
link. Nothing else in the app knows which server it is on.

What the Supabase backend does not do yet:

| | In process | Supabase |
| --- | --- | --- |
| media in a message | sent and stored | denied: the backend takes text alone, and the chat says so |
| a chat's draft in the list | written by the composer | read from other devices; the composer keeps its own on the device |
| reactions in the list | shown | none |
| push | none | the device RPCs exist; push is not wired in the app (see [Notifications](#notifications)) |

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
the demo server answering, as a network that is up but carries nothing: the
header reads Connecting (never Waiting for network), the server's link is
probed after 1 s, doubling to 16 s, and the first probe after the switch is
turned off finds it again. The network cut, by contrast, reads as no
network.

The chat list is `chat_ui`'s skin (`ChatListView` over a
`ChatListController`) over the engine's chat list: the rows move as the
order changes, and the mark of the user's own top message is the outbox's
clock or failed mark while it holds an unsent message of the chat, else one
check or two by the others' read mark. With account sync off (the tests'
default) the list shows the demo entries as they are.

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
