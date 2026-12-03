import 'dart:async';

/// Deliberately empty: the tests in this folder need the station catalog in
/// its initial state, before the shared test setup installs a station list.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await testMain();
}
