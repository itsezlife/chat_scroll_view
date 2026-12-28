import 'dart:async';

import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionPolicy;
import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/common/util/chat_copy_feedback.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/android_clipboard_toast.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/link_activation.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/link_activation_labels.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/pack_edits.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/pack_bulletins.dart';
import 'package:chat_ui/chat_ui.dart'
    show SoundPickerWords, ToneSaving, ToneSaving$Failed, ToneSaving$Saved;
import 'package:content_model/content_model.dart'
    show AppliedEdit, LibraryLimits;

/// What the open chat tells the user: its bulletins, and the notices that go
/// to whatever surface is on top.
///
/// The first group made and the last freed: every other group tells
/// something, and freeing the bulletins commits an Undo still showing.
final class ChatSession$Feedback {
  /// Feedback in the words of [surfaces]' language, raised on [bulletinSurfaces].
  ChatSession$Feedback(
    TeardownStack teardowns, {
    required this.bulletinSurfaces,
    required ChatSurfaces surfaces,
    required LibraryLimits libraryLimits,
  }) : _surfaces = surfaces,
       _libraryLimits = libraryLimits {
    teardowns
      ..add(bulletins.dispose)
      ..add(() => _$isClosed = true);
    unawaited(
      AndroidClipboardToast.confirmsCopy().then(
        (confirms) => _$systemConfirmsCopy = confirms,
      ),
    );
  }

  final ChatSurfaces _surfaces;
  final LibraryLimits _libraryLimits;

  /// The app's live surfaces: feedback raised without a context (a denial, a
  /// save's outcome, a notice from a callback) shows on the topmost, which is
  /// the chat's host while nothing is over the chat, and a sheet, a viewer or
  /// a box while one is up.
  final BulletinSurfaces bulletinSurfaces;

  /// The chat's bulletins: one slot, on the policy of the platform. Feedback
  /// the chat's own UI raises shows here directly. A pack sheet over it shows
  /// its own while it is up (`ChatSheetBulletins`).
  final BulletinController bulletins = BulletinController();

  /// How [bulletins] are drawn.
  late final BulletinBuilders builders = ChatBulletins.buildersFor(
    bulletins.policy,
  );

  /// The app's texts, in the language on now.
  AppLocalizations get l10n => _surfaces.l10n;

  // Whether the system shows its own clipboard toast; read once at start.
  bool _$systemConfirmsCopy = false;

  /// Whether the chat was closed: what a wait ends in then is not told.
  bool get isClosed => _$isClosed;
  bool _$isClosed = false;

  /// Says [text] on the topmost live surface: raised from callbacks of
  /// whatever is up (the viewer's actions, a menu's), with no context of
  /// theirs.
  void showNotice(String text) {
    if (_$isClosed) return;
    bulletinSurfaces.show(ChatBulletins.notice(text));
  }

  /// Says that [feature] has a place here but is not built yet.
  void showNotBuilt(NotBuilt feature) => showNotice(feature.text(l10n));

  /// Says what [url] would open.
  void showLink(String url) =>
      showNotice(LinkActivation.fromUrl(url).notice(l10n));

  /// Confirms that [text] was copied, where [policy]'s platform family does:
  /// the family decides it, not the trigger ([ChatCopyFeedback]).
  void showCopied(
    ChatCopyKind kind,
    String text, {
    required ChatSelectionPolicy policy,
  }) {
    if (_$isClosed || text.isEmpty) return;
    final feedback = ChatCopyFeedback.forPolicy(
      policy,
      systemConfirms: _$systemConfirmsCopy,
    );
    if (!feedback.showsToast(kind)) return;
    bulletins.show(ChatBulletins.copied(kind, ChatBulletinStrings.of(l10n)));
  }

  /// Says what an edit of the user's lists did, where a bulletin is shown for
  /// it.
  void showLibraryEdit(AppliedEdit applied) {
    if (_$isClosed) return;
    if (PackBulletins.ofLibraryEdit(
          applied,
          limits: _libraryLimits,
          bulletins: bulletins,
          strings: ChatBulletinStrings.of(l10n),
        )
        case final bulletin?) {
      bulletins.show(bulletin);
    }
  }

  /// Says that a message's sound was saved for notifications, or why it was
  /// not.
  void showToneSaving(ToneSaving saving) {
    if (_$isClosed) return;
    bulletinSurfaces.show(switch (saving) {
      ToneSaving$Saved() => Bulletin(
        title: l10n.soundPickerSaved,
        message: l10n.soundPickerSavedHint,
      ),
      ToneSaving$Failed(:final notice) => ChatBulletins.error(
        SoundPickerWords.of(ChromeStringsL10n.of(l10n).soundPicker!, notice),
      ),
    });
  }

  /// Says that packs were added or taken away, with Undo for what was taken.
  /// Where nothing can say it the edits are final at once.
  void showPackEdits(AppliedPackEdits edits) => switch (_surfaces.packStrings) {
    final strings? when !_$isClosed => bulletins.show(
      PackBulletins.ofPackEdits(edits, strings),
    ),
    _ => edits.commit(),
  };

  /// Says that the server refused an edit: the message went back to its text.
  /// On the topmost surface, as a denial is.
  void showEditFailed() => bulletinSurfaces.show(
    ChatBulletins.editFailed(ChatBulletinStrings.of(l10n)),
  );

  /// Says that what the user edited could not be sent with its edits.
  void showEditLost() => bulletinSurfaces.show(
    ChatBulletins.editLost(ChatBulletinStrings.of(l10n)),
  );
}
