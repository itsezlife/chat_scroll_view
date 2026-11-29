# listen_bridge

The pure-Dart packages signal change through `package:listen`. The Flutter
packages and hosts use Flutter foundation's `Listenable`, `ValueListenable`,
`ChangeNotifier` and `ValueNotifier`, which are different types of the same
names. Where a Flutter package consumes a pure-Dart seam's signal and needs a
foundation one (a builder, `Listenable.merge`, its own API), it adapts the
signal here. It is the only Flutter package that depends on `listen`.

## Types

| Type | Role |
| --- | --- |
| `ListenableBridge` | A `listen` `Listenable` seen as a foundation `Listenable`. |
| `ValueListenableBridge<T>` | A `listen` `ValueListenable<T>` seen as a foundation `ValueListenable<T>`; `value` reads through. |

```dart
ValueListenableBuilder<List<Collection>>(
  valueListenable: ValueListenableBridge(source.collections),
  builder: (context, collections, _) => ...,
);
```

A bridge holds no listeners of its own: adding and removing go straight to
the source, so the source's contract holds unchanged (no dedup on add, the
assertions of a disposed notifier, a throwing listener going to `listen`'s
`Listenable.onError`). Two bridges of one source are equal, so one built
afresh in `build` does not make a builder resubscribe. The source's owner
disposes it; a bridge has nothing to dispose.
