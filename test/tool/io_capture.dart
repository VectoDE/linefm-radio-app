import 'dart:async';
import 'dart:io';

/// A [Stdout] that collects what is written instead of printing it. Only the
/// members the tools use are implemented.
class _Collector implements Stdout {
  final StringBuffer buffer = StringBuffer();

  @override
  void write(Object? object) => buffer.write(object);

  @override
  void writeln([Object? object = '']) => buffer.writeln(object);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Output of a captured run.
typedef Captured<T> = ({T result, String out, String err});

/// Runs [body] with [stdout] and [stderr] redirected into strings.
Future<Captured<T>> capture<T>(FutureOr<T> Function() body) async {
  final out = _Collector();
  final err = _Collector();
  final T result = await IOOverrides.runZoned<Future<T>>(
    () async => await body(),
    stdout: () => out,
    stderr: () => err,
  );
  return (result: result, out: '${out.buffer}', err: '${err.buffer}');
}
