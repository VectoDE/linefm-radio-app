import 'package:linefm_radio/services/preconnect/preconnect_sink.dart';

PreconnectSink createPreconnectSink() => const _NoopSink();

class _NoopSink implements PreconnectSink {
  const _NoopSink();

  @override
  void preconnect(List<String> origins) {}

  @override
  void remove(List<String> origins) {}
}
