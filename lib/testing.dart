/// Fakes and contract suites for the seams of `chat_scroll_view`.
///
/// Opt-in: production entry points never export these, and production code
/// never imports them. Hosts run the `...Contract` suites against their own
/// implementations.
library;

export 'src/testing/chat_list_commands_contract.dart';
export 'src/testing/fake_chat_list_commands.dart';
