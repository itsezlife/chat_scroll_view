import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_action_id.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_catalog.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_media.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_offer.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_contains_emoji_button.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_gap_band.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_packs_column.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_pointer_row.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_surface.dart';
import 'package:chat_ui/chat_ui.dart' show MessageMenuEntry;
import 'package:content_model/content_model.dart' show PackSource;
import 'package:flutter/widgets.dart';

/// Draws a [MessageMenuOffer] on the package's menu ([ChatMessageMenu.show])
/// in the app's chrome, and answers what the user chose. It decides nothing
/// of what is offered.
abstract final class MessageMenuPresenter {
  /// Shows [offer] in [chrome], in the language at [context], until a row is
  /// chosen, the menu is dismissed (null) or [row] leaves or moves.
  /// [packs] titles the pack of the contains-emoji entry; without it the
  /// entry is not drawn.
  static Future<ChatMessageMenuResult?> show(
    BuildContext context,
    MessageMenuOffer offer, {
    required MessageMenuChrome chrome,
    required ChatSelectionPolicy selectionPolicy,
    required ChatRowPresence row,
    PackSource? packs,
  }) async {
    final request = offer.request;
    final surface = MessageMenuSurface(chrome);
    final surfaces = BulletinSurfaces.maybeOf(context);
    final packsInCard = chrome.emojiPacksLook != MessageContainsEmojiLook.card;
    final result = await ChatMessageMenu.show(
      context: context,
      presentation: chrome.presentation,
      messageRect: request.slotGlobal,
      tapGlobal: request.tapGlobal,
      surfaceRect: request.surfaceGlobal,
      surfaceShape: request.surfaceShape,
      visibleRect: request.bandGlobal,
      items: [
        ...rowsOf(offer, context.l10n),
        if (packs != null && packsInCard && offer.emojiPacks.isNotEmpty)
          ..._packsRows(offer, chrome, packs),
      ],
      reactions: offer.reactions,
      selectionPolicy: selectionPolicy,
      menuBuilder: (packs == null || packsInCard || offer.emojiPacks.isEmpty)
          ? null
          : (context, slots) => MessageMenuPacksColumn(
              slots: slots,
              button: MessageContainsEmojiButton(
                packs: offer.emojiPacks,
                source: packs,
                onTap: () => slots.onSelectItem(MessageMenuActionId.emojiPacks),
                surfaceBuilder: chrome.surfaceBuilder,
              ),
            ),
      // The chrome's rows, surface and appear motion, as every other menu
      // and overlay of the app moves (MessageMenuChrome).
      itemBuilder: chrome.itemBuilder,
      surfaceBuilder: chrome.surfaceBuilder,
      // The menu is a surface of its own (MessageMenuSurface).
      transitionBuilder: surface.transition,
      presence: row,
      isPresent: () => row.isPresent,
    );
    surface.leave(surfaces);
    return result;
  }

  /// The rows of [offer]'s entries in [l10n]'s language, those of its media
  /// where the policy puts them. The contains-emoji entry is no row of these:
  /// where it stands is the chrome's.
  static List<ChatMessageMenuItem> rowsOf(
    MessageMenuOffer offer,
    AppLocalizations l10n,
  ) => MessageMenuCatalog.excluding([
    for (final entry in offer.entries)
      if (entry == MessageMenuEntry.media)
        ...MessageMenuMediaRows.rowsForTargets(
          offer.mediaTargets,
          (_) => offer.itemActions,
          l10n: l10n,
          saveEntry: offer.saveEntry,
        )
      else
        ?MessageMenuCatalog.rowOf(
          entry,
          offer.policy,
          l10n: l10n,
          content: offer.content,
        ),
  ], offer.excluded);

  // The contains-emoji entry in the menu's own card, parted from its rows.
  static List<ChatMessageMenuItem> _packsRows(
    MessageMenuOffer offer,
    MessageMenuChrome chrome,
    PackSource packs,
  ) => [
    ChatMessageMenuItem.custom(
      builder: (_) => chrome.isDesktopPopup
          ? const MessageMenuPointerSeparator()
          : const MessageMenuGapBand(),
    ),
    ChatMessageMenuItem.entry(
      id: MessageMenuActionId.emojiPacks,
      // Wraps to the card's width; it does not widen it.
      builder: (context, onSelect) => MessageMenuNoIntrinsicWidth(
        child: MessageContainsEmojiButton(
          packs: offer.emojiPacks,
          source: packs,
          onTap: onSelect,
          look: chrome.emojiPacksLook,
        ),
      ),
    ),
  ];
}
