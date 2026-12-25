import 'dart:convert';

import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// One picture of [BundledPhotos]: a JPEG in the app bundle, standing in for a
/// photo a backend serves.
@immutable
final class BundledPhoto implements BundledItem {
  const BundledPhoto._(
    this.name, {
    required int width,
    required int height,
    required this.byteSize,
    required String preview,
  }) : _width = width,
       _height = height,
       _preview = preview;

  /// The file's name, without its extension.
  final String name;

  /// Its size in bytes.
  final int byteSize;

  final int _width;
  final int _height;

  // The picture at most 40 px on its long edge, a JPEG of under a kilobyte,
  // base64: the small preview a backend sends with a photo, so its cell
  // draws the blur on the first frame it is laid out, with nothing to read.
  final String _preview;

  static final Map<String, ContentPreview> _$previews = {};

  /// The small preview the photo's descriptor carries, decoded from its
  /// base64 once per process.
  ContentPreview get preview =>
      _$previews[name] ??= ContentPreview.raster(base64Decode(_preview));

  /// The name a message sends it under.
  String get fileName => '$name.jpg';

  @override
  ContentKey get key => ContentKey.document('demo-photo:$name');

  /// A still with its size, byte size, file name, media type and small
  /// preview: what a backend says of a photo.
  @override
  ContentDescriptor get descriptor => ContentDescriptor(
    key: key,
    mediaForm: MediaForm.still,
    size: ContentSize(_width, _height),
    byteSize: byteSize,
    fileName: fileName,
    mimeType: 'image/jpeg',
    preview: preview,
  );

  @override
  String get assetPath => 'assets/media_photos/$fileName';
}

/// The pictures the demo chat's media messages send, generated for it from
/// synthetic sources (`assets/media_photos/README.md`), of eight
/// proportions so single boxes and albums lay out every shape.
abstract final class BundledPhotos {
  /// 3:2.
  static const harbour = BundledPhoto._(
    'harbour',
    width: 1280,
    height: 853,
    byteSize: 26794,
    preview:
        '/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGg'
        'AAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAKKADAAQAAAABAAAAGgAAAAD/7QA4UGhv'
        'dG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8'
        'AAEQgAGgAoAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//E'
        'ALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJD'
        'NicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3'
        'eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1t'
        'fY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYH'
        'CAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQ'
        'kjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdo'
        'aWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8'
        'jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMACQkJCQkJEAkJEBYQEBAWHhYW'
        'FhYeJh4eHh4eJi4mJiYmJiYuLi4uLi4uLjc3Nzc3N0BAQEBASEhISEhISEhISP/bAEMBCw'
        'wMEhESHxERH0szKjNLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tL'
        'S0tLS0tLS0tLS//dAAQAA//aAAwDAQACEQMRAD8Ax667w9fI6tptyfkcYGa5Gnxu0biRDg'
        'g5rBOzujy07M2rm3fTL1rd/uscrU9a8oTXdKEi/wCuiH48Vz1tIWBjfhl4NdWKj7WCrx36'
        '/wCZ5uJpcktNmWqKKK8s5j//0MeiiisDyjY0bUWsLoEn5G4IrU1yzFtMuoW3+rk5OK5Ou/'
        'Hz+HDu5x6/SurCTtPlez0FUip02n0MJGDqGHenVTsf9VVyuGvTUKkoLoeMf//Z',
  );

  /// 2:3.
  static const cliff = BundledPhoto._(
    'cliff',
    width: 720,
    height: 1080,
    byteSize: 17392,
    preview:
        '/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGg'
        'AAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAGqADAAQAAAABAAAAKAAAAAD/7QA4UGhv'
        'dG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8'
        'AAEQgAKAAaAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//E'
        'ALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJD'
        'NicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3'
        'eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1t'
        'fY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYH'
        'CAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQ'
        'kjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdo'
        'aWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8'
        'jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMACQkJCQkJEAkJEBYQEBAWHhYW'
        'FhYeJh4eHh4eJi4mJiYmJiYuLi4uLi4uLjc3Nzc3N0BAQEBASEhISEhISEhISP/bAEMBCw'
        'wMEhESHxERH0szKjNLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tL'
        'S0tLS0tLS0tLS//dAAQAAv/aAAwDAQACEQMRAD8A6CdGD7utLboxfceAK4+x8XoIwlyM49'
        'abqHi9XjMdsMZ9K5fZ4tr2Xsveta/Sxl7TS1jI8VzpNfkJ2rlalmleeQyyHJNRV9JhaHsa'
        'UaXYzP/Q8tooor6M5gooooA//9Hy2iiivozmCiiigD//2Q==',
  );

  /// Square.
  static const meadow = BundledPhoto._(
    'meadow',
    width: 900,
    height: 900,
    byteSize: 16454,
    preview:
        '/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGg'
        'AAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAKKADAAQAAAABAAAAKAAAAAD/7QA4UGhv'
        'dG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8'
        'AAEQgAKAAoAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//E'
        'ALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJD'
        'NicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3'
        'eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1t'
        'fY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYH'
        'CAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQ'
        'kjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdo'
        'aWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8'
        'jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMACQkJCQkJEAkJEBYQEBAWHhYW'
        'FhYeJh4eHh4eJi4mJiYmJiYuLi4uLi4uLjc3Nzc3N0BAQEBASEhISEhISEhISP/bAEMBCw'
        'wMEhESHxERH0szKjNLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tL'
        'S0tLS0tLS0tLS//dAAQAA//aAAwDAQACEQMRAD8A5FvvVchWqrjDitK3TNfUc3upnz0ty3'
        'ElXUSkiiq8kdcspEDFSn7KsrHT9lY8wj//0ObmjImA963rS2JA4rSbTLaWdHYkbT271tx2'
        '8CDC16OHxyqUYux42Kw86ctUZcdvirSw1ohEFO2rQ6lzjsykIqXy6u7VowtTzCsf/9HZzz'
        'VpGqp3qwla0VaKSN8VFNaloNTw1QipBWx4k4IkzRmm0UGHKj//2Q==',
  );

  /// A panorama, 8:3.
  static const skyline = BundledPhoto._(
    'skyline',
    width: 1600,
    height: 600,
    byteSize: 15200,
    preview:
        '/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGg'
        'AAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAKKADAAQAAAABAAAADwAAAAD/7QA4UGhv'
        'dG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8'
        'AAEQgADwAoAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//E'
        'ALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJD'
        'NicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3'
        'eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1t'
        'fY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYH'
        'CAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQ'
        'kjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdo'
        'aWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8'
        'jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMACQkJCQkJEAkJEBYQEBAWHhYW'
        'FhYeJh4eHh4eJi4mJiYmJiYuLi4uLi4uLjc3Nzc3N0BAQEBASEhISEhISEhISP/bAEMBCw'
        'wMEhESHxERH0szKjNLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tL'
        'S0tLS0tLS0tLS//dAAQAA//aAAwDAQACEQMRAD8A62oZm2rU1Z1zJ1rarK0T5gy7uXrWWo'
        'yc1NcOWbFNUYFVN+yoW6s9ylD2VFLqx1FFFeSZH//Z',
  );

  /// A tall strip, 5:14.
  static const tower = BundledPhoto._(
    'tower',
    width: 500,
    height: 1400,
    byteSize: 15620,
    preview:
        '/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGg'
        'AAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAADqADAAQAAAABAAAAKAAAAAD/7QA4UGhv'
        'dG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8'
        'AAEQgAKAAOAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//E'
        'ALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJD'
        'NicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3'
        'eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1t'
        'fY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYH'
        'CAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQ'
        'kjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdo'
        'aWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8'
        'jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMACQkJCQkJEAkJEBYQEBAWHhYW'
        'FhYeJh4eHh4eJi4mJiYmJiYuLi4uLi4uLjc3Nzc3N0BAQEBASEhISEhISEhISP/bAEMBCw'
        'wMEhESHxERH0szKjNLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tL'
        'S0tLS0tLS0tLS//dAAQAAf/aAAwDAQACEQMRAD8Auaf/AKqrzVRsP9XV806osu/hyP/QuW'
        'PCYrQNZrk2sigfdNaQ5FVPXUjL24ydOS1P/9G5qI/dA+hq3A2Ywfaquo/6mrFt/qVql8IV'
        'HbFK3Y//2Q==',
  );

  /// A small picture, 240 x 180.
  static const pebble = BundledPhoto._(
    'pebble',
    width: 240,
    height: 180,
    byteSize: 2965,
    preview:
        '/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGg'
        'AAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAKKADAAQAAAABAAAAHgAAAAD/7QA4UGhv'
        'dG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8'
        'AAEQgAHgAoAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//E'
        'ALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJD'
        'NicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3'
        'eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1t'
        'fY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYH'
        'CAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQ'
        'kjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdo'
        'aWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8'
        'jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMACQkJCQkJEAkJEBYQEBAWHhYW'
        'FhYeJh4eHh4eJi4mJiYmJiYuLi4uLi4uLjc3Nzc3N0BAQEBASEhISEhISEhISP/bAEMBCw'
        'wMEhESHxERH0szKjNLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tL'
        'S0tLS0tLS0tLS//dAAQAA//aAAwDAQACEQMRAD8ArannbXMW/wDrDn1rr7+LfHmuPYGGY5'
        '6Gs8pkpUXBbnLlsly2OntQuBV6VU28Vg29yAOtWnugR1rWMuROLR6rRUvAOazOKmup81Q8'
        'w110KUuQGz//0LrKGG01z19YbskCuipCoYYNfM4bFSoy5onzlGtKm7o4NoZ4jgc03M7cYr'
        'tHs4nqMWEYr345zBq8o6nrRzJW1RzEFlJIwL1e/s/2rokgjj6CpcD0riq5xNyvE5Z5hJu6'
        'P//Z',
  );

  /// 4:3.
  static const dunes = BundledPhoto._(
    'dunes',
    width: 1200,
    height: 900,
    byteSize: 20699,
    preview:
        '/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGg'
        'AAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAKKADAAQAAAABAAAAHgAAAAD/7QA4UGhv'
        'dG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8'
        'AAEQgAHgAoAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//E'
        'ALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJD'
        'NicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3'
        'eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1t'
        'fY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYH'
        'CAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQ'
        'kjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdo'
        'aWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8'
        'jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMACQkJCQkJEAkJEBYQEBAWHhYW'
        'FhYeJh4eHh4eJi4mJiYmJiYuLi4uLi4uLjc3Nzc3N0BAQEBASEhISEhISEhISP/bAEMBCw'
        'wMEhESHxERH0szKjNLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tL'
        'S0tLS0tLS0tLS//dAAQAA//aAAwDAQACEQMRAD8AkkNUXarU7YrMkkrjwlJtXPaihGaoGa'
        'mM9RF69ynRNUiQtTd1QlqTdXWqRVj/0M68ukDlQelZTT5rQu7dC5YCsxogK7sulQdKLSPX'
        'oYiE4poYZabvpSgpu0V7MeTodSkg30m6jaKTbV+6O6P/2Q==',
  );

  /// 4:5.
  static const lagoon = BundledPhoto._(
    'lagoon',
    width: 1080,
    height: 1350,
    byteSize: 28473,
    preview:
        '/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGg'
        'AAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAIKADAAQAAAABAAAAKAAAAAD/7QA4UGhv'
        'dG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8'
        'AAEQgAKAAgAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//E'
        'ALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJD'
        'NicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3'
        'eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1t'
        'fY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYH'
        'CAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQ'
        'kjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdo'
        'aWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8'
        'jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMACQkJCQkJEAkJEBYQEBAWHhYW'
        'FhYeJh4eHh4eJi4mJiYmJiYuLi4uLi4uLjc3Nzc3N0BAQEBASEhISEhISEhISP/bAEMBCw'
        'wMEhESHxERH0szKjNLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tL'
        'S0tLS0tLS0tLS//dAAQAAv/aAAwDAQACEQMRAD8A1JNSSY5TOPemrPmsRDirCsRXn5hCpR'
        'qvW6PLpYlzV2bayVYR6yI5Kuo9Z0a9zrjI/9CotTA1AKlFdOaU02z5ugywjYNXo2rOFWo2'
        'r5Ne5Ox6cJH/0aYqQVGKkFelj1ufL0iQVOhqAVKnWvjMQrTPTpn/2Q==',
  );

  /// Every picture.
  static const List<BundledPhoto> all = [
    harbour,
    cliff,
    meadow,
    skyline,
    tower,
    pebble,
    dunes,
    lagoon,
  ];

  static final Map<ContentKey, BundledPhoto> _byKey = {
    for (final photo in all) photo.key: photo,
  };

  /// The picture of [key], or null for content that is not one.
  static BundledPhoto? of(ContentKey key) => _byKey[key];

  /// The descriptor of every picture, for the host's asset pipeline.
  static Iterable<ContentDescriptor> get descriptors =>
      all.map((photo) => photo.descriptor);
}
