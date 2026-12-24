/// What a picked file says of itself: the size of a picture, the size and the
/// length of a video.
library;

import 'dart:convert';
import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

/// 24 by 8 pixels, to be shown turned by a quarter.
const String _turnedJpeg =
    '/9j/4AAQSkZJRgABAQAAAQABAAD/4QAiRXhpZgAATU0AKgAAAAgAAQESAAMAAAABAAYAAAAAAAD/2wBDAFA3PEY8MlBGQUZaVVBfeMiCeG5uePWvuZHI////////////////////////////////////////////////////2wBDAVVaWnhpeOuCguv/////////////////////////////////////////////////////////////////////////wAARCAAIABgDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwCOiiioOgKKKKAP/9k=';

AttachItem _item(
  AttachKind kind, {
  required AttachSource source,
  AttachFacts facts = const AttachFacts(name: 'a'),
}) => AttachItem(
  id: const AttachItemId('a'),
  source: source,
  kind: kind,
  facts: facts,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a photo is as large as it is shown', () async {
    final folder = Directory.systemTemp.createTempSync('facts_');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/a.jpg')
      ..writeAsBytesSync(base64Decode(_turnedJpeg));
    final facts = await const AttachFactsReader().read(
      _item(AttachKind.photo, source: AttachSource.file(file.path)),
    );
    expect(
      facts,
      const AttachFacts(name: 'a', dimensions: AttachDimensions(8, 24)),
    );
  });

  test('a video tells its size and its length', () async {
    final asked = <String>[];
    final reader = AttachFactsReader(
      probe: (path) async {
        asked.add(path);
        return const SourceVideo(
          dimensions: MediaDimensions(720, 1280),
          duration: Duration(seconds: 7),
          codec: SourceCodec.h264,
        );
      },
    );
    final facts = await reader.read(
      _item(AttachKind.video, source: const AttachSource.file('/v.mp4')),
    );
    expect(asked, ['/v.mp4']);
    expect(facts.dimensions, const AttachDimensions(720, 1280));
    expect(facts.duration, const Duration(seconds: 7));
  });

  test(
    'what is no file here, or nothing to measure, stays as it was',
    () async {
      const known = AttachFacts(name: 'a', byteSize: 3);
      for (final (kind, source) in const [
        (AttachKind.photo, AttachSource.blob('a')),
        (AttachKind.photo, AttachSource.library('a')),
        (AttachKind.file, AttachSource.file('/none')),
        (AttachKind.video, AttachSource.file('/none')),
      ]) {
        expect(
          await const AttachFactsReader().read(
            _item(kind, source: source, facts: known),
          ),
          known,
        );
      }
    },
  );

  test('a photo that cannot be read fails', () {
    expect(
      const AttachFactsReader().read(
        _item(AttachKind.photo, source: const AttachSource.file('/none')),
      ),
      throwsA(isA<Object>()),
    );
  });
}
