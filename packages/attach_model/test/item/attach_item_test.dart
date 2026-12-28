import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:test/test.dart';

void main() {
  group('an edited item', () {
    test('reads its derived output in place of the source', () {
      final source = AttachItems.video('v');
      final edited = source.copyWith(
        edits: ItemEdits(recipe: const [1, 2, 3]),
        derived: const DerivedOutput(
          localKey: 'local:v-edit',
          dimensions: AttachDimensions(848, 478),
          duration: Duration(seconds: 3),
          muted: true,
        ),
      );

      expect(source.isEdited, isFalse);
      expect(source.effectiveDimensions, const AttachDimensions(1920, 1080));
      expect(source.isMuted, isFalse);

      expect(edited.isEdited, isTrue);
      expect(edited.effectiveDimensions, const AttachDimensions(848, 478));
      expect(edited.effectiveDuration, const Duration(seconds: 3));
      expect(edited.isMuted, isTrue);
    });

    test('a derived output that moves makes the item an animation', () {
      final photo = AttachItems.photo('p').copyWith(
        derived: const DerivedOutput(localKey: 'local:p', animated: true),
      );

      expect(photo.kind, AttachKind.photo);
      expect(photo.isAnimated, isTrue);
    });

    test('is held against a size limit by what the edit makes of it, never '
        'by its source', () {
      const facts = AttachFacts(byteSize: 900);
      final video = AttachItems.video('v').copyWith(facts: facts);
      expect(video.effectiveByteSize, 900);
      expect(
        video
            .copyWith(derived: const DerivedOutput(byteSize: 90))
            .effectiveByteSize,
        90,
      );
      expect(
        video.copyWith(derived: const DerivedOutput()).effectiveByteSize,
        isNull,
        reason: 'not known',
      );
    });

    test('muted is an animation, unless the edit made something else of '
        'it', () {
      AttachKind kindOf(DerivedOutput derived) =>
          AttachItems.video('v', derived: derived).effectiveKind;
      expect(kindOf(const DerivedOutput()), AttachKind.video);
      expect(kindOf(const DerivedOutput(muted: true)), AttachKind.animation);
      expect(
        kindOf(const DerivedOutput(muted: true, kind: AttachKind.photo)),
        AttachKind.photo,
      );
    });

    test('what is read out of the source fills in only what the pick did not '
        'tell', () {
      const picked = AttachFacts(
        name: 'a.mp4',
        byteSize: 9,
        dimensions: AttachDimensions(4, 3),
      );
      const second = Duration(seconds: 1);
      expect(
        picked.measured(
          dimensions: const AttachDimensions(8, 6),
          duration: second,
        ),
        const AttachFacts(
          name: 'a.mp4',
          byteSize: 9,
          dimensions: AttachDimensions(4, 3),
          duration: second,
        ),
      );
    });

    test('without a derived output the source facts stand', () {
      final photo = AttachItems.photo(
        'p',
      ).copyWith(edits: ItemEdits(recipe: const [1]));

      expect(photo.isEdited, isTrue);
      expect(photo.effectiveDimensions, const AttachDimensions(1280, 960));
      expect(photo.effectiveKind, AttachKind.photo);
    });

    for (final (kind, effective, animated) in const [
      (null, AttachKind.photo, false),
      (AttachKind.photo, AttachKind.photo, false),
      (AttachKind.video, AttachKind.video, false),
      (AttachKind.animation, AttachKind.animation, true),
    ]) {
      test('a photo whose edit makes it ${kind?.name ?? 'no other kind'} '
          'sends as ${effective.name}', () {
        final photo = AttachItems.photo('p').copyWith(
          derived: DerivedOutput(localKey: 'local:p', kind: kind),
        );

        expect(photo.kind, AttachKind.photo);
        expect(photo.effectiveKind, effective);
        expect(photo.isAnimated, animated);
      });
    }

    test('goes back to its source with withoutEdits, keeping the rest', () {
      final photo = AttachItems.photo('p', spoiler: true);
      final edited = photo.copyWith(
        edits: ItemEdits(recipe: const [1]),
        derived: const DerivedOutput(localKey: 'local:p'),
      );

      expect(edited.withoutEdits(), photo);
    });
  });

  group("an editor's result", () {
    ItemEdits edits({
      List<int> recipe = const [1, 2, 3],
      List<int>? settings = const [9],
      List<String> files = const ['a.jpg', 'b.png'],
      List<int>? motion,
    }) => ItemEdits(
      recipe: recipe,
      settings: settings,
      motion: motion,
      files: [for (final name in files) EditFile(name)],
    );

    test('is equal by its bytes and files, in any order of the files', () {
      expect(edits(), edits());
      expect(edits().hashCode, edits().hashCode);
      expect(edits(files: ['b.png', 'a.jpg', 'a.jpg']), edits());
      expect(edits(files: ['b.png', 'a.jpg']).hashCode, edits().hashCode);

      expect(edits(recipe: [1, 2, 4]), isNot(edits()));
      expect(edits(recipe: [1, 2]), isNot(edits()));
      expect(edits(settings: [8]), isNot(edits()));
      expect(edits(settings: null), isNot(edits()));
      expect(edits(settings: null), isNot(edits(settings: [])));
      expect(edits(files: ['a.jpg']), isNot(edits()));
      expect(edits(motion: [5]), edits(motion: [5]));
      expect(edits(motion: [5]), isNot(edits(motion: [6])));
      expect(edits(motion: [5]), isNot(edits()));
    });

    test('keeps its own bytes, closed to changes', () {
      final given = [1, 2, 3];
      final result = edits(recipe: given);
      given[0] = 7;

      expect(result.recipe, [1, 2, 3]);
      expect(() => result.recipe[0] = 7, throwsUnsupportedError);
      expect(result.files.clear, throwsUnsupportedError);
    });

    for (final name in ['', '.', '..', '.hidden', '../a', 'a/b', r'a\b']) {
      test('takes no file named "$name"', () {
        expect(() => edits(files: [name]), throwsArgumentError);
      });
    }

    test('says nothing of its content', () {
      expect(edits().toString(), 'ItemEdits(3 bytes, 2 files)');
    });
  });

  test('a derived output is equal by every field', () {
    const base = DerivedOutput(
      localKey: 'local:k',
      thumbnailKey: 'local:t',
      coverKey: 'local:c',
      kind: AttachKind.video,
    );

    expect(
      base,
      const DerivedOutput(
        localKey: 'local:k',
        thumbnailKey: 'local:t',
        coverKey: 'local:c',
        kind: AttachKind.video,
      ),
    );
    for (final other in const [
      DerivedOutput(
        thumbnailKey: 'local:t',
        coverKey: 'local:c',
        kind: AttachKind.video,
      ),
      DerivedOutput(
        localKey: 'local:k',
        coverKey: 'local:c',
        kind: AttachKind.video,
      ),
      DerivedOutput(
        localKey: 'local:k',
        thumbnailKey: 'local:t',
        kind: AttachKind.video,
      ),
      DerivedOutput(
        localKey: 'local:k',
        thumbnailKey: 'local:t',
        coverKey: 'local:c',
      ),
    ]) {
      expect(other, isNot(base));
    }
  });

  test('copyWith clears what it is told to', () {
    final item = AttachItems.photo(
      'p',
      timer: const AttachTimer.after(Duration(seconds: 10)),
    );

    expect(item.copyWith(clearTimer: true).timer, isNull);
    expect(item.copyWith(spoiler: true).timer, item.timer);
  });

  test('media kinds are photo, video and animation', () {
    expect(AttachKind.values.where((k) => k.isMedia), [
      AttachKind.photo,
      AttachKind.video,
      AttachKind.animation,
    ]);
  });

  test('no library file imports Flutter, dart:io or a media package', () {
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      for (final line in file.readAsLinesSync()) {
        if (RegExp(
          "^(import|export) '(package:flutter/|package:flutter_test/|package:mpx|dart:io|dart:ui)",
        ).hasMatch(line)) {
          offenders.add('${file.path}: $line');
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
