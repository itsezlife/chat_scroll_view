import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatListDataSource;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/feature/contacts/controller/contacts_state.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatKind, ChatSummary;
import 'package:control/control.dart';

/// The people of the user's direct chats, and the change that makes one a
/// contact or not.
///
/// It follows the chat list: a change shows when the account's log brings
/// the chat's summary back, not when [change] ends. Changes of different
/// people run side by side; a second one of the same person is dropped
/// while the first is on its way, which is the guard against a burst of
/// taps. The page asks before and tells the outcome after.
final class ContactsController extends StateController<ContactsState> {
  /// The people of [data]'s direct chats but the user's own
  /// ([isSaved]), changed through [commands].
  ContactsController({
    required ChatListDataSource data,
    required AccountCommands commands,
    required bool Function(CachedChatId chat) isSaved,
  }) : _source = data,
       _commands = commands,
       _isSaved = isSaved,
       super(
         initialState: ContactsState.initial(
           data: ContactsStateEntity(people: _peopleOf(data.chats, isSaved)),
         ),
       ) {
    _source.addChatsListener(_onChats);
  }

  final ChatListDataSource _source;
  final AccountCommands _commands;
  final bool Function(CachedChatId chat) _isSaved;

  /// Makes the person of [chat] a contact ([contact]) or not, and answers
  /// how that ended; null when it was dropped, a change of theirs being on
  /// its way.
  Future<AccountCommandOutcome?> change(
    ChatSummary chat, {
    required bool contact,
  }) {
    final id = chat.chat;
    if (state.data.changing.contains(id)) return Future.value();
    return handle(
      () async {
        setState(
          ContactsState.processing(
            data: state.data.copyWith(changing: {...state.data.changing, id}),
            message: 'changing',
          ),
        );
        final outcome = await _commands.contact(chat, contact: contact);
        final settled = _without(id);
        if (outcome.isDone) {
          _commit(settled, 'changed');
        } else {
          setState(
            ContactsState.failed(
              data: settled,
              message: 'refused',
              error: outcome,
            ),
          );
        }
        return outcome;
      },
      error: (error, stackTrace) async => setState(
        ContactsState.failed(
          data: _without(id),
          message: 'threw',
          error: error,
        ),
      ),
      name: 'change',
      meta: {'chat': id.value, 'contact': contact},
    );
  }

  ContactsStateEntity _without(CachedChatId id) =>
      state.data.copyWith(changing: {...state.data.changing}..remove(id));

  void _onChats(List<ChatSummary> chats) =>
      _commit(state.data.copyWith(people: _peopleOf(chats, _isSaved)), 'chats');

  // Changes overlap, so the phase is read from what is still on its way.
  void _commit(ContactsStateEntity data, String message) => setState(
    data.changing.isEmpty
        ? ContactsState.idle(data: data, message: message)
        : ContactsState.processing(data: data, message: message),
  );

  static List<ChatSummary> _peopleOf(
    List<ChatSummary> chats,
    bool Function(CachedChatId chat) isSaved,
  ) => List.unmodifiable([
    for (final chat in chats)
      if (chat.kind == ChatKind.direct && !isSaved(chat.chat)) chat,
  ]);

  @override
  void dispose() {
    _source.removeChatsListener(_onChats);
    super.dispose();
  }
}
