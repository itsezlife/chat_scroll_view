import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeWidthClass;
import 'package:content_model/content_model.dart' show ChatKind;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const none = ChatOpeningForm.none;
  const spinner = ChatOpeningForm.spinner;
  const skeleton = ChatOpeningForm.skeleton;
  const failure = ChatOpeningForm.failure;

  const presets = {
    'android': ChatOpeningPolicy.android,
    'iOS': ChatOpeningPolicy.iOS,
    'desktop': ChatOpeningPolicy.desktop,
    'web': ChatOpeningPolicy.web,
  };

  // Preset × kind × window → the form of an open that outlasted the delay.
  const waited = <String, Map<ChatKind, (ChatOpeningForm, ChatOpeningForm)>>{
    'android': {
      ChatKind.direct: (spinner, spinner),
      ChatKind.group: (skeleton, spinner),
      ChatKind.channel: (skeleton, spinner),
    },
    'iOS': {
      ChatKind.direct: (spinner, spinner),
      ChatKind.group: (skeleton, skeleton),
      ChatKind.channel: (skeleton, skeleton),
    },
    'desktop': {
      ChatKind.direct: (none, none),
      ChatKind.group: (none, none),
      ChatKind.channel: (none, none),
    },
    'web': {
      ChatKind.direct: (spinner, spinner),
      ChatKind.group: (spinner, spinner),
      ChatKind.channel: (spinner, spinner),
    },
  };

  for (final MapEntry(key: name, value: policy) in presets.entries) {
    group(name, () {
      for (final kind in ChatKind.values) {
        for (final width in ChromeWidthClass.values) {
          test('${kind.name}, ${width.name}: the form by phase', () {
            ChatOpeningForm form(
              ChatOpeningPhase phase, {
              required bool hasWaited,
            }) => policy.formOf(
              phase,
              kind: kind,
              hasWaited: hasWaited,
              width: width,
            );
            final (compact, wide) = waited[name]![kind]!;
            expect(form(ChatOpeningPhase.opening, hasWaited: false), none);
            expect(
              form(ChatOpeningPhase.opening, hasWaited: true),
              width == ChromeWidthClass.compact ? compact : wide,
            );
            for (final hasWaited in [false, true]) {
              expect(
                form(ChatOpeningPhase.failed, hasWaited: hasWaited),
                failure,
              );
              expect(form(ChatOpeningPhase.opened, hasWaited: hasWaited), none);
            }
          });
        }
      }
    });
  }

  // Phase × press → what it comes to.
  const run = ChatOpeningAnswer.run;
  const remember = ChatOpeningAnswer.remember;
  const absent = ChatOpeningAnswer.absent;
  const answers = <ChatOpeningPhase, Map<ChatOpeningPress, ChatOpeningAnswer>>{
    ChatOpeningPhase.opening: {
      ChatOpeningPress.back: run,
      ChatOpeningPress.menu: run,
      ChatOpeningPress.search: remember,
      ChatOpeningPress.field: remember,
      ChatOpeningPress.panel: remember,
      ChatOpeningPress.attach: remember,
    },
    ChatOpeningPhase.failed: {
      ChatOpeningPress.back: run,
      ChatOpeningPress.menu: run,
      ChatOpeningPress.search: absent,
      ChatOpeningPress.field: absent,
      ChatOpeningPress.panel: absent,
      ChatOpeningPress.attach: absent,
    },
    ChatOpeningPhase.opened: {
      ChatOpeningPress.back: run,
      ChatOpeningPress.menu: run,
      ChatOpeningPress.search: run,
      ChatOpeningPress.field: run,
      ChatOpeningPress.panel: run,
      ChatOpeningPress.attach: run,
    },
  };
  for (final MapEntry(key: name, value: policy) in presets.entries) {
    test('$name: what a press comes to', () {
      for (final phase in ChatOpeningPhase.values) {
        for (final press in ChatOpeningPress.values) {
          expect(
            policy.answerTo(press, phase),
            answers[phase]![press],
            reason: '$phase, $press',
          );
        }
      }
    });
  }

  test('a browser is the web on any system, and no phone is a desktop', () {
    for (final platform in TargetPlatform.values) {
      expect(
        ChatOpeningPolicy.forPlatform(platform, isWeb: true),
        same(ChatOpeningPolicy.web),
      );
      expect(
        ChatOpeningPolicy.forPlatform(platform, isWeb: false),
        same(switch (platform) {
          TargetPlatform.android => ChatOpeningPolicy.android,
          TargetPlatform.iOS => ChatOpeningPolicy.iOS,
          _ => ChatOpeningPolicy.desktop,
        }),
      );
    }
  });

  test('a copy keeps what it is not given', () {
    final copy = ChatOpeningPolicy.android.copyWith(
      delay: const Duration(milliseconds: 450),
      direct: skeleton,
    );
    expect(copy.delay, const Duration(milliseconds: 450));
    expect(copy.direct, skeleton);
    expect(copy.many, skeleton);
    expect(copy.manyWide, spinner);
  });

  test('the form shows from when a held page slides in', () {
    for (final policy in presets.values) {
      expect(policy.delay, HeldOpenPolicy.timeout);
    }
  });
}
