/// Where a recording is heard.
///
/// **Seam:** [TranscriptionRoutePolicy.routeOf].
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SpeechFailure, SpeechPlace;

const _takes = (isWired: true, refusal: null);
const _absent = (isWired: false, refusal: null);
const _tooLong = (isWired: true, refusal: SpeechFailure.tooLong());
const _noModel = (isWired: true, refusal: SpeechFailure.noModel());
const _off = (isWired: true, refusal: SpeechFailure.unavailable());
const _busy = (isWired: true, refusal: SpeechFailure.tooMany());

const _device = TranscriptionRoute.to(SpeechPlace.device);
const _server = TranscriptionRoute.to(SpeechPlace.server);
TranscriptionRoute _nowhere(SpeechFailure reason) =>
    TranscriptionRoute.nowhere(reason);

typedef _Recogniser = ({bool isWired, SpeechFailure? refusal});

void main() {
  final rows =
      <
        ({
          _Recogniser device,
          _Recogniser server,
          TranscriptionRoute byDevice,
          TranscriptionRoute byDeviceThenServer,
          TranscriptionRoute byServerThenDevice,
          TranscriptionRoute ofSecret,
        })
      >[
        (
          device: _takes,
          server: _takes,
          byDevice: _device,
          byDeviceThenServer: _device,
          byServerThenDevice: _server,
          ofSecret: _device,
        ),
        for (final refused in [_tooLong, _noModel, _off])
          (
            device: refused,
            server: _takes,
            byDevice: _nowhere(refused.refusal),
            byDeviceThenServer: _server,
            byServerThenDevice: _server,
            ofSecret: _nowhere(refused.refusal),
          ),
        (
          device: _takes,
          server: _busy,
          byDevice: _device,
          byDeviceThenServer: _device,
          byServerThenDevice: _device,
          ofSecret: _device,
        ),
        (
          device: _noModel,
          server: _busy,
          byDevice: _nowhere(const SpeechFailure.noModel()),
          byDeviceThenServer: _nowhere(const SpeechFailure.noModel()),
          byServerThenDevice: _nowhere(const SpeechFailure.tooMany()),
          ofSecret: _nowhere(const SpeechFailure.noModel()),
        ),
        (
          device: _off,
          server: _tooLong,
          byDevice: _nowhere(const SpeechFailure.unavailable()),
          byDeviceThenServer: _nowhere(const SpeechFailure.tooLong()),
          byServerThenDevice: _nowhere(const SpeechFailure.tooLong()),
          ofSecret: _nowhere(const SpeechFailure.unavailable()),
        ),
        (
          device: _takes,
          server: _absent,
          byDevice: _device,
          byDeviceThenServer: _device,
          byServerThenDevice: _device,
          ofSecret: _device,
        ),
        (
          device: _absent,
          server: _takes,
          byDevice: _server,
          byDeviceThenServer: _server,
          byServerThenDevice: _server,
          ofSecret: _nowhere(const SpeechFailure.unavailable()),
        ),
        (
          device: _absent,
          server: _absent,
          byDevice: _nowhere(const SpeechFailure.unavailable()),
          byDeviceThenServer: _nowhere(const SpeechFailure.unavailable()),
          byServerThenDevice: _nowhere(const SpeechFailure.unavailable()),
          ofSecret: _nowhere(const SpeechFailure.unavailable()),
        ),
      ];

  for (final (index, row) in rows.indexed) {
    test('row $index: device ${row.device}, server ${row.server}', () {
      var serverAsked = 0;
      TranscriptionRoute of(
        TranscriptionRoutePolicy policy, {
        bool isSecret = false,
      }) => policy.routeOf({
        if (row.device.isWired) SpeechPlace.device: () => row.device.refusal,
        if (row.server.isWired)
          SpeechPlace.server: () {
            serverAsked++;
            return row.server.refusal;
          },
      }, isSecret: isSecret);

      for (final policy in [
        TranscriptionRoutePolicy.device,
        TranscriptionRoutePolicy.deviceThenServer,
        TranscriptionRoutePolicy.serverThenDevice,
      ]) {
        expect(of(policy, isSecret: true), row.ofSecret, reason: '$policy');
      }
      expect(serverAsked, 0, reason: 'a secret one is not even described');

      expect(of(TranscriptionRoutePolicy.device), row.byDevice);
      expect(
        serverAsked,
        row.device.isWired ? 0 : lessThanOrEqualTo(1),
        reason: 'not without the word of the host',
      );
      expect(
        of(TranscriptionRoutePolicy.deviceThenServer),
        row.byDeviceThenServer,
      );
      expect(
        of(TranscriptionRoutePolicy.serverThenDevice),
        row.byServerThenDevice,
      );
    });
  }

  test('the same places are the same policy', () {
    expect(
      TranscriptionRoutePolicy([
        for (final place in [SpeechPlace.device]) place,
      ]),
      TranscriptionRoutePolicy.device,
    );
    expect(
      TranscriptionRoutePolicy.device,
      isNot(TranscriptionRoutePolicy.deviceThenServer),
    );
  });
}
