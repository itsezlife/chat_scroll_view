import 'dart:ui' show lerpDouble;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ReactionChipBox,
        ReactionChipForm,
        ReactionChipForm$Count,
        ReactionChipForm$Pictures,
        ReactionChipPerson;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// A value on its way from [from] to [to] while a row's change runs.
@immutable
final class ReactionChipRun {
  /// From [from] to [to].
  const ReactionChipRun(this.from, this.to);

  /// Still at [value].
  const ReactionChipRun.still(double value) : this(value, value);

  /// Where it starts: what was drawn when the change came.
  final double from;

  /// Where it ends.
  final double to;

  /// The value at [progress] of the change.
  double at(double progress) => lerpDouble(from, to, progress)!;

  /// A new run to [to] from where this one is at [progress].
  ReactionChipRun toward(double to, double progress) =>
      ReactionChipRun(at(progress), to);
}

/// A person's picture on a changing chip: how far from the chip's start it
/// is, and how much of it shows.
@immutable
final class ReactionPersonChange {
  /// [person] moving by [start], coming or going by [shown].
  const ReactionPersonChange(
    this.person, {
    required this.slot,
    required this.start,
    required this.shown,
  });

  /// Who.
  final ReactionChipPerson person;

  /// Its place among the pictures, the first over the others; of one that
  /// goes, the place it had.
  final int slot;

  /// The picture's distance from the chip's start.
  final ReactionChipRun start;

  /// 0 for a picture that is not there, 1 for one that is.
  final ReactionChipRun shown;
}

/// One chip through a change of its row: what it shows, how much of it is
/// there, and how far it is towards the chosen colours. A new change goes on
/// from what is drawn.
@immutable
final class ReactionChipChange {
  const ReactionChipChange._({
    required this.form,
    required this.box,
    required this.shown,
    required this.chosen,
    required this.people,
    required this.countStart,
  });

  /// A chip of [form] at rest. [box] is the chip alone, left to right.
  factory ReactionChipChange.still(
    ReactionChipForm form,
    ReactionChipBox box,
  ) => ReactionChipChange._(
    form: form,
    box: box,
    shown: const ReactionChipRun.still(1),
    chosen: ReactionChipRun.still(form.mine ? 1 : 0),
    people: [
      for (final (index, person) in _peopleOf(form).indexed)
        ReactionPersonChange(
          person,
          slot: index,
          start: ReactionChipRun.still(box.people[index].left),
          shown: const ReactionChipRun.still(1),
        ),
    ],
    countStart: box.count?.left ?? 0,
  );

  /// The chips of a row that shows [forms] from now on, after [last] drawn
  /// at [progress]: the new order, then the chips that leave.
  static List<ReactionChipChange> next(
    List<ReactionChipChange> last,
    List<ReactionChipForm> forms, {
    required double progress,
    required ReactionChipBox Function(ReactionChipForm form) boxOf,
  }) {
    final drawn = {for (final chip in last) chip.reaction: chip};
    return [
      for (final form in forms)
        switch (drawn.remove(form.reaction)) {
          final chip? => chip._to(form, boxOf(form), progress),
          null => ReactionChipChange.still(form, boxOf(form))._appearing(),
        },
      for (final chip in drawn.values)
        if (chip.shown.at(progress) > 0) chip._leaving(progress),
    ];
  }

  static List<ReactionChipPerson> _peopleOf(ReactionChipForm form) =>
      switch (form) {
        ReactionChipForm$Pictures(:final people) => people,
        ReactionChipForm$Count() => const [],
      };

  ReactionChipChange _appearing() => ReactionChipChange._(
    form: form,
    box: box,
    shown: const ReactionChipRun(0, 1),
    chosen: chosen,
    people: people,
    countStart: countStart,
  );

  ReactionChipChange _leaving(double progress) => ReactionChipChange._(
    form: form,
    box: box,
    shown: shown.toward(0, progress),
    chosen: ReactionChipRun.still(chosen.at(progress)),
    people: [
      for (final ReactionPersonChange(:person, :slot, :start, :shown) in people)
        ReactionPersonChange(
          person,
          slot: slot,
          start: ReactionChipRun.still(start.at(progress)),
          shown: ReactionChipRun.still(shown.at(progress)),
        ),
    ],
    countStart: countStart,
  );

  ReactionChipChange _to(
    ReactionChipForm form,
    ReactionChipBox box,
    double progress,
  ) {
    final drawn = {for (final change in people) change.person: change};
    return ReactionChipChange._(
      form: form,
      box: box,
      shown: shown.toward(1, progress),
      chosen: chosen.toward(form.mine ? 1 : 0, progress),
      people: [
        for (final (index, person) in _peopleOf(form).indexed)
          switch (drawn.remove(person)) {
            final change? => ReactionPersonChange(
              person,
              slot: index,
              start: change.start.toward(box.people[index].left, progress),
              shown: change.shown.toward(1, progress),
            ),
            null => ReactionPersonChange(
              person,
              slot: index,
              start: ReactionChipRun.still(box.people[index].left),
              shown: const ReactionChipRun(0, 1),
            ),
          },
        for (final change in drawn.values)
          if (change.shown.at(progress) > 0)
            ReactionPersonChange(
              change.person,
              slot: change.slot,
              start: ReactionChipRun.still(change.start.at(progress)),
              shown: change.shown.toward(0, progress),
            ),
      ],
      countStart: box.count?.left ?? countStart,
    );
  }

  /// What the chip shows at the end; of one that leaves, what it showed.
  final ReactionChipForm form;

  /// The parts' places in the chip, left to right.
  final ReactionChipBox box;

  /// 0 for a chip that is not there, 1 for one that is.
  final ReactionChipRun shown;

  /// 0 for the plain colours, 1 for the chosen ones.
  final ReactionChipRun chosen;

  /// The pictures, those that go last.
  final List<ReactionPersonChange> people;

  /// The count's distance from the chip's start; the last one it had while
  /// the chip shows pictures.
  final double countStart;

  /// The chip's reaction.
  Reaction get reaction => form.reaction;

  /// Whether the chip goes: it stays where it was and takes no press.
  bool get leaves => shown.to == 0;
}
