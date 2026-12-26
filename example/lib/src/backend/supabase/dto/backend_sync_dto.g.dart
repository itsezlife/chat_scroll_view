// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backend_sync_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BackendStateDto _$BackendStateDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendStateDto', json, ($checkedConvert) {
      final val = BackendStateDto(
        pts: $checkedConvert('pts', (v) => (v as num).toInt()),
        date: $checkedConvert('date', (v) => (v as num).toInt()),
      );
      return val;
    });

BackendUpdateDto _$BackendUpdateDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'BackendUpdateDto',
      json,
      ($checkedConvert) {
        final val = BackendUpdateDto(
          pts: $checkedConvert('pts', (v) => (v as num).toInt()),
          ptsCount: $checkedConvert('pts_count', (v) => (v as num).toInt()),
          kind: $checkedConvert('kind', (v) => v as String),
          payload: $checkedConvert(
            'payload',
            (v) => BackendPayloadDto.fromJson(v as Map<String, dynamic>),
            readValue: BackendUpdateDto._payloadWithKind,
          ),
          at: $checkedConvert('at', (v) => DateTime.parse(v as String)),
          chatId: $checkedConvert('chat_id', (v) => (v as num?)?.toInt()),
          messageId: $checkedConvert('message_id', (v) => (v as num?)?.toInt()),
        );
        return val;
      },
      fieldKeyMap: const {
        'ptsCount': 'pts_count',
        'chatId': 'chat_id',
        'messageId': 'message_id',
      },
    );

BackendDifferenceDto _$BackendDifferenceDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendDifferenceDto', json, ($checkedConvert) {
  final val = BackendDifferenceDto(
    updates: $checkedConvert(
      'updates',
      (v) => (v as List<dynamic>)
          .map((e) => BackendUpdateDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    ),
    state: $checkedConvert(
      'state',
      (v) => BackendStateDto.fromJson(v as Map<String, dynamic>),
    ),
    slice: $checkedConvert('slice', (v) => v as bool),
    tooLong: $checkedConvert('too_long', (v) => v as bool),
  );
  return val;
}, fieldKeyMap: const {'tooLong': 'too_long'});

BackendDialogsDto _$BackendDialogsDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendDialogsDto', json, ($checkedConvert) {
      final val = BackendDialogsDto(
        dialogs: $checkedConvert(
          'dialogs',
          (v) => (v as List<dynamic>)
              .map((e) => BackendDialogDto.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
        state: $checkedConvert(
          'state',
          (v) => BackendStateDto.fromJson(v as Map<String, dynamic>),
        ),
        nextPageToken: $checkedConvert('next_page_token', (v) => v as String?),
      );
      return val;
    }, fieldKeyMap: const {'nextPageToken': 'next_page_token'});

BackendPeerDialogsDto _$BackendPeerDialogsDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendPeerDialogsDto', json, ($checkedConvert) {
  final val = BackendPeerDialogsDto(
    dialogs: $checkedConvert(
      'dialogs',
      (v) => (v as List<dynamic>)
          .map((e) => BackendDialogDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    ),
    state: $checkedConvert(
      'state',
      (v) => BackendStateDto.fromJson(v as Map<String, dynamic>),
    ),
  );
  return val;
});

BackendDialogDto _$BackendDialogDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'BackendDialogDto',
  json,
  ($checkedConvert) {
    final val = BackendDialogDto(
      chatId: $checkedConvert('chat_id', (v) => (v as num).toInt()),
      kind: $checkedConvert('kind', (v) => (v as num).toInt()),
      unreadCount: $checkedConvert('unread_count', (v) => (v as num).toInt()),
      unreadMentions: $checkedConvert(
        'unread_mentions',
        (v) => (v as num).toInt(),
      ),
      readInboxMaxId: $checkedConvert(
        'read_inbox_max_id',
        (v) => (v as num).toInt(),
      ),
      readOutboxMaxId: $checkedConvert(
        'read_outbox_max_id',
        (v) => (v as num).toInt(),
      ),
      markedUnread: $checkedConvert('marked_unread', (v) => v as bool),
      folder: $checkedConvert('folder', (v) => (v as num).toInt()),
      title: $checkedConvert('title', (v) => v as String?),
      peerId: $checkedConvert('peer_id', (v) => (v as num?)?.toInt()),
      avatarUrl: $checkedConvert('avatar_url', (v) => v as String?),
      topMessage: $checkedConvert(
        'top_message',
        (v) => v == null
            ? null
            : BackendTopMessageDto.fromJson(v as Map<String, dynamic>),
      ),
      pinnedRank: $checkedConvert('pinned_rank', (v) => (v as num?)?.toInt()),
      mutedUntil: $checkedConvert('muted_until', (v) => (v as num?)?.toInt()),
      draft: $checkedConvert(
        'draft',
        (v) => v == null
            ? null
            : BackendDraftDto.fromJson(v as Map<String, dynamic>),
      ),
      unreadReactions: $checkedConvert(
        'unread_reactions',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      contact: $checkedConvert('contact', (v) => v as bool? ?? false),
      bot: $checkedConvert('bot', (v) => v as bool? ?? false),
    );
    return val;
  },
  fieldKeyMap: const {
    'chatId': 'chat_id',
    'unreadCount': 'unread_count',
    'unreadMentions': 'unread_mentions',
    'readInboxMaxId': 'read_inbox_max_id',
    'readOutboxMaxId': 'read_outbox_max_id',
    'markedUnread': 'marked_unread',
    'peerId': 'peer_id',
    'avatarUrl': 'avatar_url',
    'topMessage': 'top_message',
    'pinnedRank': 'pinned_rank',
    'mutedUntil': 'muted_until',
    'unreadReactions': 'unread_reactions',
  },
);

BackendChatFilterDto _$BackendChatFilterDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'BackendChatFilterDto',
  json,
  ($checkedConvert) {
    final val = BackendChatFilterDto(
      id: $checkedConvert('id', (v) => (v as num).toInt()),
      title: $checkedConvert('title', (v) => v as String),
      includeKinds: $checkedConvert(
        'include_kinds',
        (v) => (v as List<dynamic>)
            .map(
              (e) => $enumDecode(
                _$BackendChatFilterKindEnumMap,
                e,
                unknownValue: BackendChatFilterKind.unknown,
              ),
            )
            .toList(),
      ),
      excludeMuted: $checkedConvert('exclude_muted', (v) => v as bool),
      excludeRead: $checkedConvert('exclude_read', (v) => v as bool),
      excludeArchived: $checkedConvert('exclude_archived', (v) => v as bool),
      always: $checkedConvert(
        'always',
        (v) => (v as List<dynamic>).map((e) => (e as num).toInt()).toList(),
      ),
      never: $checkedConvert(
        'never',
        (v) => (v as List<dynamic>).map((e) => (e as num).toInt()).toList(),
      ),
      pinned: $checkedConvert(
        'pinned',
        (v) => (v as List<dynamic>).map((e) => (e as num).toInt()).toList(),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'includeKinds': 'include_kinds',
    'excludeMuted': 'exclude_muted',
    'excludeRead': 'exclude_read',
    'excludeArchived': 'exclude_archived',
  },
);

Map<String, dynamic> _$BackendChatFilterDtoToJson(
  BackendChatFilterDto instance,
) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'include_kinds': instance.includeKinds
      .map((e) => _$BackendChatFilterKindEnumMap[e]!)
      .toList(),
  'exclude_muted': instance.excludeMuted,
  'exclude_read': instance.excludeRead,
  'exclude_archived': instance.excludeArchived,
  'always': instance.always,
  'never': instance.never,
  'pinned': instance.pinned,
};

const _$BackendChatFilterKindEnumMap = {
  BackendChatFilterKind.contacts: 'contacts',
  BackendChatFilterKind.nonContacts: 'non_contacts',
  BackendChatFilterKind.groups: 'groups',
  BackendChatFilterKind.channels: 'channels',
  BackendChatFilterKind.bots: 'bots',
  BackendChatFilterKind.unknown: 'unknown',
};

BackendTopMessageDto _$BackendTopMessageDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'BackendTopMessageDto',
  json,
  ($checkedConvert) {
    final val = BackendTopMessageDto(
      id: $checkedConvert('id', (v) => (v as num).toInt()),
      senderId: $checkedConvert('sender_id', (v) => (v as num).toInt()),
      createdAt: $checkedConvert('created_at', (v) => (v as num).toInt()),
      contentPreview: $checkedConvert('content_preview', (v) => v as String),
    );
    return val;
  },
  fieldKeyMap: const {
    'senderId': 'sender_id',
    'createdAt': 'created_at',
    'contentPreview': 'content_preview',
  },
);

BackendDraftDto _$BackendDraftDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendDraftDto', json, ($checkedConvert) {
      final val = BackendDraftDto(
        text: $checkedConvert('text', (v) => v as String),
        date: $checkedConvert('date', (v) => (v as num).toInt()),
      );
      return val;
    });

BackendMessageDto _$BackendMessageDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'BackendMessageDto',
      json,
      ($checkedConvert) {
        final val = BackendMessageDto(
          id: $checkedConvert('id', (v) => (v as num).toInt()),
          senderId: $checkedConvert('sender_id', (v) => (v as num).toInt()),
          createdAt: $checkedConvert('created_at', (v) => (v as num).toInt()),
          updatedAt: $checkedConvert('updated_at', (v) => (v as num).toInt()),
          flags: $checkedConvert('flags', (v) => (v as num).toInt()),
          content: $checkedConvert('content', (v) => v as String),
          extra: $checkedConvert(
            'extra',
            (v) => v == null
                ? null
                : BackendMessageExtraDto.fromJson(v as Map<String, dynamic>),
          ),
          clientMessageId: $checkedConvert(
            'client_message_id',
            (v) => v as String?,
          ),
          reactions: $checkedConvert(
            'reactions',
            (v) => v == null
                ? null
                : BackendReactionsDto.fromJson(v as Map<String, dynamic>),
          ),
          contentOpened: $checkedConvert(
            'content_opened',
            (v) => v as bool? ?? false,
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'senderId': 'sender_id',
        'createdAt': 'created_at',
        'updatedAt': 'updated_at',
        'clientMessageId': 'client_message_id',
        'contentOpened': 'content_opened',
      },
    );

BackendMessageExtraDto _$BackendMessageExtraDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'BackendMessageExtraDto',
  json,
  ($checkedConvert) {
    final val = BackendMessageExtraDto(
      legacySender: $checkedConvert('legacy_sender', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {'legacySender': 'legacy_sender'},
);

BackendReactionsDto _$BackendReactionsDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendReactionsDto', json, ($checkedConvert) {
      final val = BackendReactionsDto(
        counts: $checkedConvert(
          'counts',
          (v) => (v as List<dynamic>)
              .map(
                (e) =>
                    BackendReactionCountDto.fromJson(e as Map<String, dynamic>),
              )
              .toList(),
        ),
        recent: $checkedConvert(
          'recent',
          (v) => (v as List<dynamic>)
              .map((e) => BackendReactorDto.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
        canSeeList: $checkedConvert('can_see_list', (v) => v as bool),
      );
      return val;
    }, fieldKeyMap: const {'canSeeList': 'can_see_list'});

BackendReactionCountDto _$BackendReactionCountDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendReactionCountDto', json, ($checkedConvert) {
  final val = BackendReactionCountDto(
    reaction: $checkedConvert('reaction', (v) => v as String),
    count: $checkedConvert('count', (v) => (v as num).toInt()),
    chosenOrder: $checkedConvert('chosen_order', (v) => (v as num?)?.toInt()),
  );
  return val;
}, fieldKeyMap: const {'chosenOrder': 'chosen_order'});

BackendReactorDto _$BackendReactorDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendReactorDto', json, ($checkedConvert) {
      final val = BackendReactorDto(
        userId: $checkedConvert('user_id', (v) => (v as num).toInt()),
        reaction: $checkedConvert('reaction', (v) => v as String),
        date: $checkedConvert('date', (v) => (v as num).toInt()),
        unread: $checkedConvert('unread', (v) => v as bool),
        mine: $checkedConvert('mine', (v) => v as bool),
      );
      return val;
    }, fieldKeyMap: const {'userId': 'user_id'});

BackendReactorsPageDto _$BackendReactorsPageDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('BackendReactorsPageDto', json, ($checkedConvert) {
  final val = BackendReactorsPageDto(
    reactors: $checkedConvert(
      'reactors',
      (v) => (v as List<dynamic>)
          .map((e) => BackendReactorDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    ),
    total: $checkedConvert('total', (v) => (v as num).toInt()),
    nextCursor: $checkedConvert('next_cursor', (v) => v as String?),
  );
  return val;
}, fieldKeyMap: const {'nextCursor': 'next_cursor'});

BackendReactionRulesDto _$BackendReactionRulesDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'BackendReactionRulesDto',
  json,
  ($checkedConvert) {
    final val = BackendReactionRulesDto(
      mode: $checkedConvert('mode', (v) => v as String),
      list: $checkedConvert(
        'list',
        (v) => (v as List<dynamic>).map((e) => e as String).toList(),
      ),
      ownLimit: $checkedConvert('own_limit', (v) => (v as num).toInt()),
      distinctLimit: $checkedConvert(
        'distinct_limit',
        (v) => (v as num).toInt(),
      ),
      custom: $checkedConvert('custom', (v) => v as bool),
      canReact: $checkedConvert('can_react', (v) => v as bool),
    );
    return val;
  },
  fieldKeyMap: const {
    'ownLimit': 'own_limit',
    'distinctLimit': 'distinct_limit',
    'canReact': 'can_react',
  },
);

BackendCountersDto _$BackendCountersDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'BackendCountersDto',
      json,
      ($checkedConvert) {
        final val = BackendCountersDto(
          unreadCount: $checkedConvert(
            'unread_count',
            (v) => (v as num).toInt(),
          ),
          unreadMentions: $checkedConvert(
            'unread_mentions',
            (v) => (v as num).toInt(),
          ),
          readInboxMaxId: $checkedConvert(
            'read_inbox_max_id',
            (v) => (v as num).toInt(),
          ),
          readOutboxMaxId: $checkedConvert(
            'read_outbox_max_id',
            (v) => (v as num).toInt(),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'unreadCount': 'unread_count',
        'unreadMentions': 'unread_mentions',
        'readInboxMaxId': 'read_inbox_max_id',
        'readOutboxMaxId': 'read_outbox_max_id',
      },
    );

BackendJoinDto _$BackendJoinDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('BackendJoinDto', json, ($checkedConvert) {
      final val = BackendJoinDto(
        userId: $checkedConvert('user_id', (v) => (v as num).toInt()),
        state: $checkedConvert(
          'state',
          (v) => BackendStateDto.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    }, fieldKeyMap: const {'userId': 'user_id'});

BackendPayloadDto$NewMessage _$BackendPayloadDto$NewMessageFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  r'BackendPayloadDto$NewMessage',
  json,
  ($checkedConvert) {
    final val = BackendPayloadDto$NewMessage(
      message: $checkedConvert(
        'message',
        (v) => BackendMessageDto.fromJson(v as Map<String, dynamic>),
      ),
      outgoing: $checkedConvert('outgoing', (v) => v as bool),
      mentionsMe: $checkedConvert('mentions_me', (v) => v as bool),
      counters: $checkedConvert(
        'counters',
        (v) => v == null
            ? null
            : BackendCountersDto.fromJson(v as Map<String, dynamic>),
      ),
    );
    return val;
  },
  fieldKeyMap: const {'mentionsMe': 'mentions_me'},
);

BackendPayloadDto$EditMessage _$BackendPayloadDto$EditMessageFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  r'BackendPayloadDto$EditMessage',
  json,
  ($checkedConvert) {
    final val = BackendPayloadDto$EditMessage(
      message: $checkedConvert(
        'message',
        (v) => BackendMessageDto.fromJson(v as Map<String, dynamic>),
      ),
      reactions: $checkedConvert(
        'reactions',
        (v) => v == null
            ? null
            : BackendReactionsDto.fromJson(v as Map<String, dynamic>),
      ),
      contentOpened: $checkedConvert(
        'content_opened',
        (v) => v as bool? ?? false,
      ),
    );
    return val;
  },
  fieldKeyMap: const {'contentOpened': 'content_opened'},
);

BackendPayloadDto$ContentOpened _$BackendPayloadDto$ContentOpenedFromJson(
  Map<String, dynamic> json,
) =>
    $checkedCreate(r'BackendPayloadDto$ContentOpened', json, ($checkedConvert) {
      final val = BackendPayloadDto$ContentOpened(
        ids: $checkedConvert(
          'ids',
          (v) => (v as List<dynamic>).map((e) => (e as num).toInt()).toList(),
        ),
      );
      return val;
    });

BackendPayloadDto$MessageReactions _$BackendPayloadDto$MessageReactionsFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(r'BackendPayloadDto$MessageReactions', json, (
  $checkedConvert,
) {
  final val = BackendPayloadDto$MessageReactions(
    reactions: $checkedConvert(
      'reactions',
      (v) => v == null
          ? null
          : BackendReactionsDto.fromJson(v as Map<String, dynamic>),
    ),
  );
  return val;
});

BackendPayloadDto$DeleteMessages _$BackendPayloadDto$DeleteMessagesFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  r'BackendPayloadDto$DeleteMessages',
  json,
  ($checkedConvert) {
    final val = BackendPayloadDto$DeleteMessages(
      ids: $checkedConvert(
        'ids',
        (v) => (v as List<dynamic>).map((e) => (e as num).toInt()).toList(),
      ),
      topChanged: $checkedConvert('top_changed', (v) => v as bool),
      newTop: $checkedConvert(
        'new_top',
        (v) => v == null
            ? null
            : BackendTopMessageDto.fromJson(v as Map<String, dynamic>),
      ),
      counters: $checkedConvert(
        'counters',
        (v) => v == null
            ? null
            : BackendCountersDto.fromJson(v as Map<String, dynamic>),
      ),
    );
    return val;
  },
  fieldKeyMap: const {'topChanged': 'top_changed', 'newTop': 'new_top'},
);

BackendPayloadDto$ReadInbox _$BackendPayloadDto$ReadInboxFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  r'BackendPayloadDto$ReadInbox',
  json,
  ($checkedConvert) {
    final val = BackendPayloadDto$ReadInbox(
      maxId: $checkedConvert('max_id', (v) => (v as num).toInt()),
      stillUnreadCount: $checkedConvert(
        'still_unread_count',
        (v) => (v as num).toInt(),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'maxId': 'max_id',
    'stillUnreadCount': 'still_unread_count',
  },
);

BackendPayloadDto$ReadOutbox _$BackendPayloadDto$ReadOutboxFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(r'BackendPayloadDto$ReadOutbox', json, ($checkedConvert) {
  final val = BackendPayloadDto$ReadOutbox(
    maxId: $checkedConvert('max_id', (v) => (v as num).toInt()),
  );
  return val;
}, fieldKeyMap: const {'maxId': 'max_id'});

BackendPayloadDto$ChatSummary _$BackendPayloadDto$ChatSummaryFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(r'BackendPayloadDto$ChatSummary', json, ($checkedConvert) {
  final val = BackendPayloadDto$ChatSummary(
    dialog: $checkedConvert(
      'dialog',
      (v) => BackendDialogDto.fromJson(v as Map<String, dynamic>),
    ),
  );
  return val;
});

BackendPayloadDto$Draft _$BackendPayloadDto$DraftFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(r'BackendPayloadDto$Draft', json, ($checkedConvert) {
  final val = BackendPayloadDto$Draft(
    draft: $checkedConvert(
      'draft',
      (v) => v == null
          ? null
          : BackendDraftDto.fromJson(v as Map<String, dynamic>),
    ),
  );
  return val;
});

BackendPayloadDto$PinnedOrder _$BackendPayloadDto$PinnedOrderFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(r'BackendPayloadDto$PinnedOrder', json, ($checkedConvert) {
  final val = BackendPayloadDto$PinnedOrder(
    chatIds: $checkedConvert(
      'chat_ids',
      (v) => (v as List<dynamic>).map((e) => (e as num).toInt()).toList(),
    ),
  );
  return val;
}, fieldKeyMap: const {'chatIds': 'chat_ids'});

BackendPayloadDto$Filters _$BackendPayloadDto$FiltersFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(r'BackendPayloadDto$Filters', json, ($checkedConvert) {
  final val = BackendPayloadDto$Filters(
    filters: $checkedConvert(
      'filters',
      (v) => (v as List<dynamic>)
          .map((e) => BackendChatFilterDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    ),
  );
  return val;
});

BackendPayloadDto$NotifySettings _$BackendPayloadDto$NotifySettingsFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(r'BackendPayloadDto$NotifySettings', json, (
  $checkedConvert,
) {
  final val = BackendPayloadDto$NotifySettings(
    settings: $checkedConvert(
      'settings',
      (v) => BackendNotifySettingsDto.fromJson(v as Map<String, dynamic>),
    ),
  );
  return val;
});
