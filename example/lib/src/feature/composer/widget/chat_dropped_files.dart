import 'package:flutter/widgets.dart';
import 'package:mpx_library/mpx_library.dart';

/// Files let go on a chat's row, on their way into the chat the row opens:
/// the row's page adds them once they are read, or why they are not to come;
/// the chat takes them once it can show its confirm box. One of the two may be ready long before the
/// other.
final class ChatDroppedFiles extends ChangeNotifier {
  List<IntakeFile> _files = const [];
  List<DropRefusal> _refusals = const [];

  /// Adds files that were read.
  void add(List<IntakeFile> files) {
    _files = [..._files, ...files];
    notifyListeners();
  }

  /// Adds why something let go gave no file: told in the chat, as a notice on
  /// the row's page would be under it.
  void refuse(DropRefusal reason) {
    _refusals = [..._refusals, reason];
    notifyListeners();
  }

  /// What was not taken yet, each handed out once.
  ({List<IntakeFile> files, List<DropRefusal> refusals}) take() {
    final taken = (files: _files, refusals: _refusals);
    _files = const [];
    _refusals = const [];
    return taken;
  }
}

/// Puts the files let go on a chat's row above the chat it opens.
class ChatDroppedFilesScope extends InheritedWidget {
  /// The [files] for the chat in [child].
  const ChatDroppedFilesScope({
    required this.files,
    required super.child,
    super.key,
  });

  /// The files on their way.
  final ChatDroppedFiles files;

  @override
  bool updateShouldNotify(ChatDroppedFilesScope oldWidget) =>
      !identical(files, oldWidget.files);
}

/// Where a chat that can show its confirm box gets the files let go on its
/// row: [onFiles] is called once the page has slid in, and for files that
/// come later.
class ChatDroppedFilesReceiver extends StatefulWidget {
  /// Receives for [child].
  const ChatDroppedFilesReceiver({
    required this.onFiles,
    required this.onRefused,
    required this.child,
    super.key,
  });

  /// Called with the files, in the receiver's own context.
  final void Function(BuildContext context, List<IntakeFile> files) onFiles;

  /// Called with why something let go gave no file.
  final ValueChanged<DropRefusal> onRefused;

  /// The chat.
  final Widget child;

  @override
  State<ChatDroppedFilesReceiver> createState() =>
      _ChatDroppedFilesReceiverState();
}

class _ChatDroppedFilesReceiverState extends State<ChatDroppedFilesReceiver> {
  ChatDroppedFiles? _files;
  Animation<double>? _opening;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final files = _files = context
          .getInheritedWidgetOfExactType<ChatDroppedFilesScope>()
          ?.files;
      if (files == null) return;
      files.addListener(_take);
      _opening = ModalRoute.of(context)?.animation
        ?..addStatusListener(_onOpening);
      _take();
    });
  }

  void _onOpening(AnimationStatus _) => _take();

  void _take() {
    final dropped = _files;
    if (!mounted || dropped == null) return;
    if (!(_opening?.isCompleted ?? true)) return;
    final (:files, :refusals) = dropped.take();
    refusals.forEach(widget.onRefused);
    if (files.isNotEmpty) widget.onFiles(context, files);
  }

  @override
  void dispose() {
    _files?.removeListener(_take);
    _opening?.removeStatusListener(_onOpening);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
