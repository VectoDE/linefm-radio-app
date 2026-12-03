import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Attrappe für einen Kindprozess (`Process`): die Test-Seite füllt stdout und
/// stderr und beendet ihn mit [finish].
class FakeProcess implements Process {
  final StreamController<List<int>> _stdout = StreamController<List<int>>();
  final StreamController<List<int>> _stderr = StreamController<List<int>>();
  final StreamController<List<int>> _stdin = StreamController<List<int>>();
  final Completer<int> _exit = Completer<int>();

  /// Everything the code under test wrote to stdin.
  final List<String> written = [];

  FakeProcess() {
    _stdin.stream.listen((chunk) => written.add(utf8.decode(chunk)));
    stdin = IOSink(_stdin);
  }

  @override
  late final IOSink stdin;

  void out(String text) => _stdout.add(utf8.encode(text));

  void err(String text) => _stderr.add(utf8.encode(text));

  Future<void> finish(int code) async {
    await _stdout.close();
    await _stderr.close();
    _exit.complete(code);
  }

  /// Closes stdin so that the next write fails.
  Future<void> closeStdin() => stdin.close();

  @override
  Stream<List<int>> get stdout => _stdout.stream;

  @override
  Stream<List<int>> get stderr => _stderr.stream;

  @override
  Future<int> get exitCode => _exit.future;

  @override
  int get pid => 4711;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) => true;
}

/// One recorded call of a [ProcessLog].
typedef ProcessCall = ({String exe, List<String> args, ProcessStartMode? mode});

/// Records `run` and `start` calls and answers with prepared results.
class ProcessLog {
  final List<ProcessCall> runs = [];
  final List<ProcessCall> starts = [];

  /// Answer of `run`; may throw.
  FutureOr<ProcessResult> Function(ProcessCall call) onRun = (_) =>
      ProcessResult(1, 0, '', '');

  /// Answer of `start`; may throw.
  FutureOr<Process> Function(ProcessCall call) onStart = (_) => FakeProcess();

  Future<ProcessResult> run(String exe, List<String> args) async {
    final call = (exe: exe, args: args, mode: null);
    runs.add(call);
    return onRun(call);
  }

  Future<Process> start(
    String exe,
    List<String> args, {
    ProcessStartMode? mode,
  }) async {
    final call = (exe: exe, args: args, mode: mode);
    starts.add(call);
    return onStart(call);
  }
}
