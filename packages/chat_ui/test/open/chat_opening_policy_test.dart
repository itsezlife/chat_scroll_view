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

  // Preset × what waits → what a message sent meanwhile leaves of it.
  const sent = ChatOpeningForm.sent;
  const afterSend = <String, Map<ChatOpeningForm, ChatOpeningForm>>{
    'android': {none: sent, spinner: sent, skeleton: skeleton},
    'iOS': {none: sent, spinner: sent, skeleton: sent},
    'desktop': {none: none},
    'web': {none: none, spinner: spinner},
  };
  for (final MapEntry(key: name, value: policy) in presets.entries) {
    test('$name: what a message sent meanwhile leaves of the form', () {
      for (final kind in ChatKind.values) {
        for (final width in ChromeWidthClass.values) {
          for (final hasWaited in [false, true]) {
            ChatOpeningForm form(
              ChatOpeningPhase phase, {
              required bool hasSent,
            }) => policy.formOf(
              phase,
              kind: kind,
              hasWaited: hasWaited,
              hasSent: hasSent,
              width: width,
            );
            expect(
              form(ChatOpeningPhase.opening, hasSent: true),
              afterSend[name]![form(ChatOpeningPhase.opening, hasSent: false)],
              reason: '$kind, $width, waited $hasWaited',
            );
            expect(form(ChatOpeningPhase.failed, hasSent: true), failure);
            expect(form(ChatOpeningPhase.opened, hasSent: true), none);
          }
        }
      }
    });
  }

  test('every control is there from the start; a chat that failed keeps its '
      'back and its menu', () {
    const kept = {ChatOpeningPress.back, ChatOpeningPress.menu};
    for (final policy in presets.values) {
      for (final press in ChatOpeningPress.values) {
        expect(policy.has(press, ChatOpeningPhase.opening), isTrue);
        expect(policy.has(press, ChatOpeningPhase.opened), isTrue);
        expect(
          policy.has(press, ChatOpeningPhase.failed),
          kept.contains(press),
        );
      }
    }
  });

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
    expect(copy.sent, ChatOpeningSent.underSkeleton);
    expect(
      copy.copyWith(sent: ChatOpeningSent.withChat).sent,
      ChatOpeningSent.withChat,
    );
  });

  test('the form shows from when a held page slides in', () {
    for (final policy in presets.values) {
      expect(policy.delay, HeldOpenPolicy.timeout);
    }
  });
}
