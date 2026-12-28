import 'package:content_model/content_model.dart';
import 'package:content_model/src/testing/fake_gate.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:listen/listen.dart';

/// An in-memory [ToneCatalog] for tests, whose host is the test.
final class FakeToneCatalog implements ToneCatalog {
  /// A catalogue whose host has [known]; every file is ready but those of
  /// [pending].
  FakeToneCatalog({
    List<NoticeTone> known = const [],
    Set<NoticeToneId> pending = const {},
    this.rules = ToneRules.ios,
  }) : _known = List.of(known),
       _pending = Set.of(pending);

  final List<NoticeTone> _known;
  final Set<NoticeToneId> _pending;
  final ValueNotifier<List<NoticeTone>> _$tones = ValueNotifier(const []);

  /// Holds [load], [resolve], [add] and [remove] while paused.
  final FakeGate gate = FakeGate();

  /// Thrown by every call while not null.
  Exception? failure;

  /// Every id asked of [resolve], in order.
  final List<NoticeToneId> resolved = [];

  /// Every candidate given to [add], in order.
  final List<ToneCandidate> offered = [];

  int _added = 0;

  /// The file of [id] came to the device.
  void bring(NoticeToneId id) => _pending.remove(id);

  /// The tone [id] is gone from the host, as when another device removed it;
  /// the next [load] tells.
  void lose(NoticeToneId id) => _known.removeWhere((tone) => tone.id == id);

  /// Where the file of [id] is once ready.
  static Uri fileOf(NoticeToneId id) => Uri(scheme: 'fake', path: id);

  @override
  final ToneRules rules;

  @override
  ValueListenable<List<NoticeTone>> get tones => _$tones;

  @override
  Future<void> load() async {
    await _reach();
    _tell();
  }

  @override
  Future<ToneFile> resolve(NoticeToneId id) async {
    resolved.add(id);
    await _reach();
    if (!_known.any((tone) => tone.id == id)) return const ToneFile.missing();
    if (_pending.contains(id)) return const ToneFile.pending();
    return ToneFile.ready(fileOf(id));
  }

  @override
  Future<ToneAddition> add(ToneCandidate candidate) async {
    offered.add(candidate);
    await _reach();
    final saved = _known
        .where((tone) => tone.origin == NoticeToneOrigin.account)
        .length;
    if (rules.check(candidate, saved: saved) case final reason?) {
      return ToneAddition.refused(reason);
    }
    final tone = NoticeTone(
      id: NoticeToneId('added-${++_added}'),
      title: candidate.name,
      origin: NoticeToneOrigin.account,
    );
    _known.add(tone);
    _tell();
    return ToneAddition.added(tone);
  }

  @override
  Future<void> remove(NoticeToneId id) async {
    await _reach();
    _known.removeWhere(
      (tone) => tone.id == id && tone.origin == NoticeToneOrigin.account,
    );
    _tell();
  }

  Future<void> _reach() async {
    await gate.turn();
    if (failure case final failure?) throw failure;
  }

  void _tell() {
    if (ValueEquality.lists(_known, _$tones.value)) return;
    _$tones.value = List.unmodifiable(_known);
  }

  /// Releases [tones].
  void dispose() => _$tones.dispose();
}
