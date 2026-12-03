import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/api/song_change_socket.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../support/test_doubles.dart';

const _frame =
    '{"id":12,"title":"River","started_at":"2026-11-18 21:31:46 +0100",'
    '"ends_at":"2026-11-18 21:32:46 +0100","artist":{"name":"Tom Gregory"},'
    '"live":true,"type":"song","station":"linefm"}';

class _FakeSink implements WebSocketSink {
  int closes = 0;

  @override
  Future<void> close([int? closeCode, String? closeReason]) async => closes++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Channel that the test drives by hand.
class _FakeChannel implements WebSocketChannel {
  _FakeChannel({this.gate = const _Ready.immediate()});

  final _Ready gate;
  final StreamController<Object?> incoming = StreamController<Object?>(
    sync: true,
  );
  final _FakeSink fakeSink = _FakeSink();

  @override
  Future<void> get ready => gate.future;

  @override
  Stream<Object?> get stream => incoming.stream;

  @override
  WebSocketSink get sink => fakeSink;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Ready {
  const _Ready.immediate() : _completer = null;
  _Ready.pending() : _completer = Completer<void>();

  final Completer<void>? _completer;

  Future<void> get future => _completer?.future ?? Future<void>.value();

  void complete() => _completer!.complete();

  void fail() => _completer!.completeError(StateError('refused'));
}

Future<void> _until(bool Function() cond) async {
  for (var i = 0; i < 300 && !cond(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(cond(), isTrue);
}

void main() {
  group('TrafficGuard', () {
    test('Fuchsia is not a desktop', () {
      expect(
        TrafficGuard.platformAllowsWebSocket(TargetPlatform.fuchsia),
        isFalse,
      );
    });

    test('reset forgets what was counted', () {
      final guard = TrafficGuard(
        maxKbPerMinute: 1,
        platformAllowed: true,
        clock: FakeClock(DateTime.utc(2026)),
      )..record(4096);
      expect(guard.exceeded, isTrue);
      guard.reset();
      expect(guard.kbPerMinute, 0);
      expect(guard.allowed, isTrue);
    });
  });

  group('slugs', () {
    test('fixed slugs are used as given', () {
      final socket = WebSocketSongChangeSocket(slugs: <String>{'a'});
      expect(socket.slugs, <String>{'a'});
    });

    test('otherwise the current station list, computed once per list', () {
      final socket = WebSocketSongChangeSocket();
      final first = socket.slugs;
      expect(first, containsAll(stationsCatalog.map((s) => s.slug)));
      expect(identical(socket.slugs, first), isTrue);
    });
  });

  group('connection', () {
    WebSocketSongChangeSocket socketFor(
      List<_FakeChannel> channels, {
      TrafficGuard? guard,
      Duration cooldown = const Duration(milliseconds: 40),
      Object? Function(Uri uri)? onConnect,
    }) => WebSocketSongChangeSocket(
      uri: Uri.parse('ws://example.test/'),
      slugs: <String>{'linefm'},
      guard: guard ?? TrafficGuard(platformAllowed: true),
      minBackoff: const Duration(milliseconds: 5),
      maxBackoff: const Duration(milliseconds: 10),
      cooldown: cooldown,
      connector: (uri) {
        onConnect?.call(uri);
        return channels.removeAt(0);
      },
    );

    test('a second connect while connected changes nothing', () async {
      final channel = _FakeChannel();
      var connects = 0;
      final socket = socketFor(<_FakeChannel>[
        channel,
      ], onConnect: (_) => connects++);
      await socket.connect();
      expect(socket.isLive, isTrue);
      await socket.connect();
      expect(connects, 1);
      // Closing twice is harmless as well (the state stays idle).
      await socket.close();
      await socket.close();
      expect(socket.isLive, isFalse);
      expect(socket.state, SongChangeSocketState.idle);
      await socket.dispose();
    });

    test('text, binary and other frames', () async {
      final channel = _FakeChannel();
      final socket = socketFor(<_FakeChannel>[channel]);
      final got = <SongChange>[];
      final sub = socket.changes.listen(got.add);
      await socket.connect();
      channel.incoming
        ..add(_frame)
        ..add(utf8.encode(_frame))
        ..add(42)
        ..addError(StateError('broken frame'));
      await pumpEventQueue();
      expect(got.map((c) => c.track.title), <String>['River', 'River']);
      await sub.cancel();
      await socket.dispose();
    });

    test('a refused connection is retried', () async {
      final first = _FakeChannel(gate: _Ready.pending());
      final second = _FakeChannel();
      final socket = socketFor(<_FakeChannel>[first, second]);
      final states = <SongChangeSocketState>[];
      final sub = socket.states.listen(states.add);
      final connecting = socket.connect();
      first.gate.fail();
      await connecting;
      await pumpEventQueue();
      expect(states, contains(SongChangeSocketState.reconnecting));
      await _until(() => socket.isLive);
      await sub.cancel();
      await socket.dispose();
    });

    test('closing while connecting drops the late channel', () async {
      final late = _FakeChannel(gate: _Ready.pending());
      final socket = socketFor(<_FakeChannel>[late]);
      final connecting = socket.connect();
      await socket.close();
      late.gate.complete();
      await connecting;
      await pumpEventQueue();
      expect(late.fakeSink.closes, greaterThan(0));
      expect(socket.state, SongChangeSocketState.idle);
      await socket.dispose();
    });

    test('a refusal after closing leaves the socket idle', () async {
      final late = _FakeChannel(gate: _Ready.pending());
      final socket = socketFor(<_FakeChannel>[late]);
      final connecting = socket.connect();
      await socket.close();
      late.gate.fail();
      await connecting;
      expect(socket.state, SongChangeSocketState.idle);
      await socket.dispose();
    });

    test('the traffic budget pauses, then the guard is reset', () async {
      final first = _FakeChannel();
      final second = _FakeChannel();
      var connects = 0;
      final socket = socketFor(
        <_FakeChannel>[first, second],
        guard: TrafficGuard(maxKbPerMinute: 1, platformAllowed: true),
        onConnect: (_) => connects++,
      );
      await socket.connect();
      first.incoming.add(List<String>.filled(10, _frame).join('\n'));
      await _until(
        () => socket.state == SongChangeSocketState.blockedByTraffic,
      );
      // After the pause the guard starts from zero and connects again.
      await _until(() => connects == 2);
      await _until(() => socket.isLive);
      await socket.dispose();
    });

    test(
      'a dropped connection after data restarts the failure count',
      () async {
        final first = _FakeChannel();
        final second = _FakeChannel();
        final socket = socketFor(<_FakeChannel>[first, second]);
        await socket.connect();
        first.incoming.add(_frame);
        await first.incoming.close();
        await _until(
          () =>
              socket.state == SongChangeSocketState.reconnecting ||
              (socket.isLive && first.fakeSink.closes > 0),
        );
        await _until(() => socket.isLive);
        await socket.dispose();
      },
    );
  });
}
