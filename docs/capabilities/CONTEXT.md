# Chat Capabilities

What the user may do in one chat, as the chat packages see it: an outcome
for each action and, when denied, why. The host resolves its backend's
rights into this value; the packages only read it, draw their controls'
denied forms and hand feedback back to the host. Covers the pure-Dart
`chat_capabilities` leaf.

Decisions: [ADR 049](../adr/049-chat-capabilities.md).

## Language

**Chat capabilities**:
One immutable value per chat that says, group by group (sending, write access, slow mode, protection, limits, editing, reactions, and later groups), what the user may do there. Carries outcomes and reasons, never a backend's protocol flags. No value means everything is allowed, and for **editing** the user's own messages for a time.
_Avoid_: Permissions, rights (for the resolved value), chat flags, banned rights

**Capability**:
One action's outcome in the **chat capabilities**: allowed, or denied with a **denial reason**. Carries no text.
_Avoid_: Permission, flag, enabled bool

**Denial reason**:
Why a **capability** is denied: for everyone in the chat, for this user (until a time or for good), lifted by something the user can do (an opaque host kind), or another host reason; a package adds four of its own, no write access (a replacing input row), a send held behind a message still sending, an **edit obstacle**, and a **reaction** the chat's rules refused. The host picks the feedback text from it.
_Avoid_: Error, ban type, restriction message

**Protection**:
The group of the **chat capabilities** that keeps content in the chat: whether copy, forward and save are allowed and whether screen capture is blocked, for the chat, with a message's own flag added on top by the caller, since the chat's value knows no messages. It changes live: menus and the viewer lose their entries at once.
_Avoid_: No-forwards, copy restriction, DRM, secure mode

**Slow mode**:
The group of the **chat capabilities** that allows one send unit per interval (an album is one unit): the interval, when the next send is allowed, and whether a message is still sending. Read by the composer's countdown and the picker's one-send rule.
_Avoid_: Rate limit, cooldown, throttle

**Editing**:
The group of the **chat capabilities** for messages already sent: whether the user may edit text and media, whether every message or only their own, and for how long (the **edit window**). The chat's value knows no messages; the **message edit policy** adds the message's facts.
_Avoid_: Edit permission, can-edit flag

**Edit window**:
How long after it was sent a message may be edited; none for a scheduled message. On some platforms an edit already open gets a grace after it, elsewhere the server decides at the save.
_Avoid_: Edit timeout, edit limit

**Message edit policy**:
The one place that decides whether a message may be edited, what may take the place of its media and whether its own picture opens in the editor, asked when an edit opens and again when it is saved. A preset per platform.
_Avoid_: Can-edit check, editability rule

**Edit obstacle**:
What about a message itself keeps it from being edited: not sent, nothing in it to edit this way, forwarded, someone else's, the **edit window** passed, a kind its album does not take, protected content in the viewer, a file not on the device.
_Avoid_: Edit error, block reason

**Capability action**:
What the user attempts, named for feedback: sending text, each media kind, stickers, link previews, polls, inline results, sending now (slow mode), copy, forward, save, editing a message's text, changing its media, reacting. Stable names. Screen capture is a flag of **Protection**, not an action.
_Avoid_: Chat action (reads as a typing status), permission name

**Capability feedback**:
The host's two hooks, passed beside the **chat capabilities**: the text a package draws in place for a denied control (none means the package's silent form) and the report that the user attempted a denied action, which the host shows as a tooltip, toast or bulletin. Packages never show their own denial text; every attempt is logged, with or without a hook.
_Avoid_: Denial toast, error handler
