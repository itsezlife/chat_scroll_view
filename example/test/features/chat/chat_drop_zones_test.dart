/// Which cards a drag over the chat gets: by rights, an edit, an open box.
library;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_drop_zones.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const desktop = AttachSheetPolicy.desktop();
  ChatCapabilities media(MediaKindSet allowed) => ChatCapabilities(
    sending: SendingCapabilities(media: SendableMedia(allowed: allowed)),
  );

  DropZonePolicy zones(
    ChatCapabilities capabilities, {
    bool isEditing = false,
    bool isBoxOpen = false,
    AttachSheetPolicy family = desktop,
  }) => ChatDropZones.of(
    family,
    capabilities: capabilities,
    isEditing: isEditing,
    isBoxOpen: isBoxOpen,
  );

  test('the family has its own; an edit and an open box have theirs', () {
    const all = ChatCapabilities();
    expect(zones(all), const DropZonePolicy.desktop());
    expect(zones(all, isEditing: true), isA<DropZonePolicy$Edit>());
    expect(
      zones(all, isBoxOpen: true, family: const AttachSheetPolicy.web()),
      const DropZonePolicy.openBoxWeb(),
    );
  });

  test('none where the user may not write, whatever is open or edited', () {
    const readOnly = ChatCapabilities(writeAccess: WriteAccess.readOnly());
    for (final (isEditing, isBoxOpen) in const [
      (false, false),
      (true, false),
      (false, true),
    ]) {
      expect(
        zones(readOnly, isEditing: isEditing, isBoxOpen: isBoxOpen),
        const DropZonePolicy.none(),
      );
    }
  });

  test('none without a single file right; one is enough', () {
    expect(zones(media(MediaKindSet.none)), const DropZonePolicy.none());
    expect(
      zones(media(MediaKindSet.of(const [MediaKind.voice]))),
      const DropZonePolicy.none(),
    );
    expect(
      zones(media(MediaKindSet.of(const [MediaKind.file]))),
      const DropZonePolicy.desktop(),
    );
  });
}
