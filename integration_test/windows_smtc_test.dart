// Windows integration test: media controls (System Media Transport Controls,
// SMTC) show what the app plays.
//
// The real smtc_windows bridge is attached to a small audio handler. The test
// pushes a track and a playing state through the handler and then asks
// Windows itself (tool/ci/windows_smtc_sessions.ps1, WinRT media session
// manager) which media sessions exist: the title, the artist and the play
// state must show up there.
//
// Runs only in CI (workflow itest-windows.yml):
//   flutter test integration_test/windows_smtc_test.dart -d windows
//
// Not checked here: pressing the buttons of the flyout (needs operating
// system input), the artwork picture (it is fetched by Windows from an
// http address; the test has no network) and the look of the flyout.

import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:linefm_radio/platform/desktop/hotkeys_impl.dart';
import 'package:linefm_radio/services/audio/native_audio_init_io.dart';

const String _title = 'SMTC Test Track';
const String _artist = 'SMTC Test Artist';

/// Plain handler: the test drives its streams, nothing is played.
class _TestHandler extends BaseAudioHandler {}

/// Media sessions known to Windows right now (see the script header).
Future<List<Map<String, Object?>>> _windowsSessions() async {
  final result = await Process.run('powershell.exe', <String>[
    '-NoProfile',
    '-NonInteractive',
    '-File',
    'tool/ci/windows_smtc_sessions.ps1',
  ]);
  if (result.exitCode != 0) {
    fail('windows_smtc_sessions.ps1 failed: ${result.stderr}');
  }
  final decoded = jsonDecode((result.stdout as String).trim());
  return (decoded as List<Object?>).cast<Map<String, Object?>>().toList(
    growable: false,
  );
}

/// Polls until a session with [title] exists or [timeout] has passed.
Future<Map<String, Object?>?> _waitForSession(
  String title, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    final sessions = await _windowsSessions();
    for (final s in sessions) {
      if (s['title'] == title) return s;
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  return null;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late _TestHandler handler;
  Object? bridge;

  setUpAll(() async {
    handler = _TestHandler();
    bridge = await attachDesktopMediaControls(handler);
  });

  tearDownAll(() async {
    final b = bridge;
    if (b is WindowsSmtcBridge) await b.dispose();
  });

  test('the SMTC bridge starts and the app reports it as active', () {
    expect(
      bridge,
      isA<WindowsSmtcBridge>(),
      reason: 'the Rust library of smtc_windows must load on Windows',
    );
    expect(
      HotkeyManagerDesktopHotkeys.smtcActive,
      isTrue,
      reason: 'media keys must go to SMTC, not to a global shortcut',
    );
  });

  test('Windows shows the title, the artist and the play state', () async {
    handler.mediaItem.add(
      const MediaItem(id: 'smtc-test', title: _title, artist: _artist),
    );
    handler.playbackState.add(
      PlaybackState(
        processingState: AudioProcessingState.ready,
        playing: true,
        controls: <MediaControl>[MediaControl.pause],
      ),
    );

    final session = await _waitForSession(_title);
    expect(
      session,
      isNotNull,
      reason: 'no media session with the pushed title appeared in Windows',
    );
    expect(session!['artist'], _artist);
    expect(session['status'], 'Playing');

    handler.playbackState.add(
      PlaybackState(
        processingState: AudioProcessingState.ready,
        controls: <MediaControl>[MediaControl.play],
      ),
    );
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    var status = '';
    while (DateTime.now().isBefore(deadline) && status != 'Paused') {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final now = await _windowsSessions();
      status =
          now.firstWhere(
                (s) => s['title'] == _title,
                orElse: () => <String, Object?>{},
              )['status']
              as String? ??
          '';
    }
    expect(status, 'Paused');
  });
}
