import 'package:content_model/content_model.dart';

/// What the app knows of a piece of content from its key; null for a key it
/// cannot describe.
typedef DescribeContent = ContentDescriptor? Function(ContentKey key);

/// One piece of content the in-process server keeps in the app bundle: what the
/// asset pipeline is told of it, and where the bundle holds the file.
abstract interface class BundledItem {
  /// The item's content identity.
  ContentKey get key;

  /// What the pipeline needs to make it.
  ContentDescriptor get descriptor;

  /// Where the bundle holds the file.
  String get assetPath;
}
