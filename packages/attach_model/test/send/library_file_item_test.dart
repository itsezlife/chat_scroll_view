/// A library photo or video picked to go as a file: an attach item of kind
/// file over a library source, through the selection, the send plan and the
/// send option visibility.
library;

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

const _android = AttachPolicy.android();
const _ios = AttachPolicy.ios();
const _desktop = AttachPolicy.desktop();
const _web = AttachPolicy.web();
const _all = [_android, _ios, _desktop, _web];

const _caption = RichText.plain('hello');

SendPlan$Ready _ready(
  AttachPolicy policy,
  List<AttachItem> items, {
  RichText caption = RichText.empty,
  SendOptions options = const SendOptions(),
}) =>
    planSend(
          SendRequest(items: items, caption: caption, options: options),
          policy,
          const AttachLimits(),
        )
        as SendPlan$Ready;

/// Each planned send as its form and its items, `*` on the one that carries
/// the batch caption, `text` for the caption on its own.
List<String> _shape(SendPlan$Ready plan) => [
  for (final send in plan.sends)
    switch (send) {
      PlannedSend$Single(:final item, :final form, :final caption) =>
        '${form.name}(${item.id}${caption == null ? '' : '*'})',
      PlannedSend$Group(:final items, :final form, :final captionIndex) =>
        '${form.name}(${[for (final (i, item) in items.indexed) '${item.id}${i == captionIndex ? '*' : ''}'].join(',')})',
      PlannedSend$Text() => 'text',
    },
];

void main() {
  final photo = AttachItems.photo('p');
  final video = AttachItems.video('v');
  final photoFile = AttachItems.photo('pf').asFile();
  final videoFile = AttachItems.video('vf').asFile();
  final gifFile = AttachItems.animation('gf').asFile();
  final document = AttachItems.file('d');

  test('is the same pick as a file: the source, the facts, the id and the '
      'caption stay; what only media has goes', () {
    final media =
        AttachItems.video(
          'v',
          spoiler: true,
          timer: const AttachTimer.once(),
          derived: const DerivedOutput(localKey: 'local:v', muted: true),
        ).copyWith(
          caption: _caption,
          edits: const ItemEdits(version: 1, recipe: 'trim'),
        );

    final file = media.asFile();

    expect(file.kind, AttachKind.file);
    expect(file.id, media.id);
    expect(file.source, const AttachSource.library('v'));
    expect(file.facts, media.facts);
    expect(file.caption, _caption);
    expect(file.spoiler, isFalse);
    expect(file.timer, isNull);
    expect(file.isEdited, isFalse);
  });

  group('the send plan', () {
    test('media and library files in one send, by platform', () {
      final items = [photo, video, photoFile, videoFile, gifFile, document];
      const table = {
        _android: ['media(p*,v)', 'file(pf,vf,gf,d)'],
        _ios: ['media(p*,v)', 'file(pf,vf,gf,d)'],
        _desktop: ['media(p,v)', 'file(pf,vf,gf,d*)'],
        _web: ['text', 'media(p,v)', 'file(pf,vf,gf,d)'],
      };
      for (final MapEntry(key: policy, value: sends) in table.entries) {
        expect(
          _shape(_ready(policy, items, caption: _caption)),
          sends,
          reason: '$policy',
        );
      }
    });

    test('a library file between photos starts a send of its own', () {
      for (final policy in _all) {
        expect(
          _shape(_ready(policy, [photo, photoFile, AttachItems.photo('q')])),
          ['media(p)', 'file(pf)', 'media(q)'],
          reason: '$policy',
        );
      }
    });

    test('ungrouped, each goes alone in its own form', () {
      for (final policy in _all) {
        expect(
          _shape(
            _ready(policy, [
              photo,
              photoFile,
              document,
            ], options: const SendOptions(grouped: false)),
          ),
          ['media(p)', 'file(pf)', 'file(d)'],
          reason: '$policy',
        );
      }
    });

    test('a timer and a spoiler set on it do not apply: it keeps its group '
        'and can be scheduled, and the media keep theirs', () {
      final marked = photoFile.copyWith(
        spoiler: true,
        timer: const AttachTimer.once(),
      );
      final hidden = AttachItems.photo('p', spoiler: true);
      for (final policy in _all) {
        final plan = _ready(policy, [
          hidden,
          video,
          marked,
          document,
        ], options: SendOptions(schedule: SendSchedule.at(DateTime(2030))));
        expect(_shape(plan), ['media(p,v)', 'file(pf,d)'], reason: '$policy');
        final [media, files] = plan.sends.cast<PlannedSend$Group>();
        expect(media.items.first.spoiler, isTrue);
        expect(files.items.first.spoiler, isFalse);
        expect(files.items.first.timer, isNull);
      }
    });
  });

  test('an asset picked as a file and picked again as media is one item: the '
      'first occurrence wins until it is deselected', () {
    final media = AttachItems.photo('a');
    final selection = AttachSelection(
      policy: _android,
      limits: const AttachLimits(),
    )..toggle(media.asFile());

    selection.toggleRange([AttachItems.photo('b'), media]);
    expect(selection.items.map((i) => (i.id.value, i.kind)), [
      ('a', AttachKind.file),
      ('b', AttachKind.photo),
    ]);

    selection
      ..toggle(media)
      ..toggle(media);
    expect(selection.items.map((i) => (i.id.value, i.kind)), [
      ('b', AttachKind.photo),
      ('a', AttachKind.photo),
    ]);
  });

  group('the send options count it as a file', () {
    SendOptionVisibility visibility(
      AttachPolicy policy,
      List<AttachItem> items, {
      AttachLimits limits = const AttachLimits(),
    }) => SendOptionVisibility(
      items: items,
      caption: _caption,
      options: const SendOptions(),
      policy: policy,
      limits: limits,
    );

    test('alone: nothing that is for media', () {
      final large = AttachItems.photo('l', width: 4000, height: 3000).asFile();
      for (final policy in _all) {
        final shown = visibility(policy, [large, videoFile]);
        expect(shown.sendAsFile, isFalse, reason: '$policy');
        expect(shown.highQuality, isFalse, reason: '$policy');
        expect(shown.captionAbove, isFalse, reason: '$policy');
        expect(shown.spoiler, isFalse, reason: '$policy');
        expect(shown.asDocumentsCheckbox, isFalse, reason: '$policy');
        expect(shown.withoutGrouping, isTrue, reason: '$policy');
        expect(shown.groupCheckbox, isTrue, reason: '$policy');
      }
    });

    test('beside a photo: the photo can still go as a file or under a '
        'spoiler, not with its caption above', () {
      for (final policy in _all) {
        final shown = visibility(policy, [photo, photoFile]);
        expect(shown.sendAsFile, isTrue, reason: '$policy');
        expect(shown.spoiler, isTrue, reason: '$policy');
        expect(shown.captionAbove, isFalse, reason: '$policy');
        expect(shown.highQuality, isFalse, reason: '$policy');
      }
    });
  });
}
