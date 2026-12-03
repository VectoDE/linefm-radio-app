import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/share/file_delivery_io.dart';
import 'package:linefm_radio/services/share/file_delivery_stub.dart' as stub;
import 'package:linefm_radio/services/share/music_links.dart';
import 'package:linefm_radio/services/share/share_feedback.dart';
import 'package:linefm_radio/services/share/system_share_service.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/feature_host.dart';

const _share = MethodChannel('dev.fluttercommunity.plus/share');
const _launcher = MethodChannel('plugins.flutter.io/url_launcher');
const _selector = MethodChannel('plugins.flutter.io/file_selector');
const _paths = MethodChannel('plugins.flutter.io/path_provider');

class _ThrowingBackend implements ShareBackend {
  @override
  bool get isWeb => false;

  @override
  TargetPlatform get platform => TargetPlatform.android;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #shareText) {
      return Future<ShareStatus>.error(StateError('no share menu'));
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('MusicLinks', () {
    const track = Track(artist: 'Michael Calfan', title: 'Waterfall & Co');

    test('search links encode artist and title', () {
      expect(
        MusicLinks.spotify(track).toString(),
        'https://open.spotify.com/search/Michael%20Calfan%20Waterfall%20%26%20Co',
      );
      expect(
        MusicLinks.youtubeMusic(track).toString(),
        'https://music.youtube.com/search?q=Michael+Calfan+Waterfall+%26+Co',
      );
    });

    test('Apple Music uses the track URL of the hit, if any', () {
      expect(MusicLinks.appleMusic(null), isNull);
      expect(
        MusicLinks.appleMusic('https://music.apple.com/x'),
        Uri.parse('https://music.apple.com/x'),
      );
    });
  });

  group('file delivery', () {
    test('Linux reads XDG_DOWNLOAD_DIR from user-dirs.dirs', () {
      final dir = downloadDirectory(
        environment: <String, String>{'HOME': '/home/u'},
        windows: false,
        linux: true,
        readFile: (path) {
          expect(path, '/home/u/.config/user-dirs.dirs');
          return '# comment\nXDG_DOWNLOAD_DIR="\$HOME/Heruntergeladen"\n';
        },
      );
      expect(dir!.path, '/home/u/Heruntergeladen');
    });

    test('Linux without a matching line or file uses ~/Downloads', () {
      final env = <String, String>{'HOME': '/home/u'};
      final plain = downloadDirectory(
        environment: env,
        windows: false,
        linux: true,
        readFile: (_) => 'XDG_MUSIC_DIR="/m"\n',
      );
      expect(plain!.path, '/home/u${Platform.pathSeparator}Downloads');
      final missing = downloadDirectory(
        environment: env,
        windows: false,
        linux: true,
        readFile: (_) => throw const FileSystemException('none'),
      );
      expect(missing!.path, '/home/u${Platform.pathSeparator}Downloads');
    });

    test('Windows takes USERPROFILE and never reads XDG', () {
      final dir = downloadDirectory(
        environment: <String, String>{'USERPROFILE': r'C:\Users\u'},
        windows: true,
        linux: false,
        readFile: (_) => fail('must not read'),
      );
      expect(dir!.path, startsWith(r'C:\Users\u'));
    });

    test('Linux without a user-dirs file falls back to ~/Downloads', () async {
      final home = await Directory.systemTemp.createTemp('linefm_home');
      addTearDown(() => home.delete(recursive: true));
      final env = <String, String>{'HOME': home.path};
      expect(
        downloadDirectory(environment: env, windows: false, linux: true)!.path,
        '${home.path}${Platform.pathSeparator}Downloads',
      );
      Directory('${home.path}/.config').createSync();
      File('${home.path}/.config/user-dirs.dirs')
          .writeAsStringSync('XDG_DOWNLOAD_DIR="\$HOME/Laden"\n');
      expect(
        downloadDirectory(environment: env, windows: false, linux: true)!.path,
        '${home.path}/Laden',
      );
    });

    test('the real system is the default', () {
      final env = Platform.environment;
      final home = Platform.isWindows ? env['USERPROFILE'] : env['HOME'];
      expect(downloadDirectory() == null, home == null || home.isEmpty);
    });

    test('no folder: saving fails', () async {
      await expectLater(
        saveToDownloadFolder(
          'a.csv',
          Uint8List(0),
          environment: <String, String>{},
        ),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('the browser download is unavailable outside the browser', () {
      expect(
        () => triggerBrowserDownload('a', Uint8List(0), 'text/plain'),
        throwsUnsupportedError,
      );
      expect(
        () => stub.triggerBrowserDownload('a', Uint8List(0), 'text/plain'),
        throwsUnsupportedError,
      );
      expect(
        stub.saveToDownloadFolder('a', Uint8List(0)),
        throwsUnsupportedError,
      );
    });

    test('the folder comes from the environment when none is given', () async {
      final tmp = await Directory.systemTemp.createTemp('linefm_dl');
      addTearDown(() => tmp.delete(recursive: true));
      final path = await saveToDownloadFolder(
        'a.txt',
        Uint8List.fromList(<int>[1]),
        environment: <String, String>{
          'USERPROFILE': tmp.path,
          'HOME': tmp.path,
        },
      );
      expect(File(path).readAsBytesSync(), <int>[1]);
      expect(path, contains('Downloads'));
    });
  });

  group('ShareFeedback', () {
    setUp(ignoreCupertinoDelegateWarning);

    test('the bus delivers emitted feedback', () async {
      final seen = <ShareFeedbackKind>[];
      final sub = ShareFeedbackBus.stream.listen((f) => seen.add(f.kind));
      ShareFeedbackBus.emit(const ShareFeedback(ShareFeedbackKind.copied));
      await pumpEventQueue();
      await sub.cancel();
      expect(seen, <ShareFeedbackKind>[ShareFeedbackKind.copied]);
    });

    testWidgets('a saved file without a path and no messenger do not throw', (
      tester,
    ) async {
      final controller = StreamController<ShareFeedback>.broadcast();
      addTearDown(controller.close);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Localizations(
            locale: const Locale('de'),
            delegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
            ],
            child: ShareFeedbackListener(
              stream: controller.stream,
              child: const SizedBox(),
            ),
          ),
        ),
      );
      controller.add(const ShareFeedback(ShareFeedbackKind.savedTo));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('SystemShareService failures', () {
    test('a throwing share menu reports a failure', () async {
      final seen = <ShareFeedbackKind>[];
      final service = SystemShareService(
        webBaseUrl: 'https://linefm.de',
        locale: () => const Locale('en'),
        backend: _ThrowingBackend(),
        feedback: (f) => seen.add(f.kind),
      );
      await service.shareSong(
        unknownStation('linefm'),
        const Track(artist: 'A', title: 'B'),
      );
      expect(seen, <ShareFeedbackKind>[ShareFeedbackKind.failed]);
    });
  });

  group('PluginShareBackend', () {
    late Directory temp;
    late Object? Function(MethodCall) onShare;
    late Object? Function(MethodCall) onLaunch;
    late Object? Function(MethodCall) onSelect;
    final clipboard = <String>[];

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('linefm_share');
      onShare = (_) => 'dev.fluttercommunity.plus/share/success';
      onLaunch = (_) => true;
      onSelect = (_) => null;
      clipboard.clear();
      messenger
        ..setMockMethodCallHandler(_share, (c) async => onShare(c))
        ..setMockMethodCallHandler(_launcher, (c) async => onLaunch(c))
        ..setMockMethodCallHandler(_selector, (c) async => onSelect(c))
        ..setMockMethodCallHandler(_paths, (c) async => temp.path)
        ..setMockMethodCallHandler(SystemChannels.platform, (c) async {
          if (c.method == 'Clipboard.setData') {
            clipboard.add((c.arguments as Map)['text'] as String);
          }
          return null;
        });
    });

    tearDown(() async {
      for (final c in [
        _share,
        _launcher,
        _selector,
        _paths,
        SystemChannels.platform,
      ]) {
        messenger.setMockMethodCallHandler(c, null);
      }
      await temp.delete(recursive: true);
    });

    final bytes = Uint8List.fromList(<int>[1, 2, 3]);

    test('reports the platform', () {
      const backend = PluginShareBackend();
      expect(backend.isWeb, isFalse);
      expect(backend.platform, defaultTargetPlatform);
    });

    test('shareText maps the share result', () async {
      const backend = PluginShareBackend();
      expect(await backend.shareText('x'), ShareStatus.shared);
      onShare = (_) => '';
      expect(await backend.shareText('x'), ShareStatus.dismissed);
      onShare = (_) => 'dev.fluttercommunity.plus/share/unavailable';
      expect(await backend.shareText('x'), ShareStatus.shared);
      onShare = (_) => throw PlatformException(code: 'none');
      expect(await backend.shareText('x'), ShareStatus.unavailable);
    });

    test('shareFile passes the file name and maps errors', () async {
      const backend = PluginShareBackend();
      MethodCall? seen;
      onShare = (c) {
        seen = c;
        return 'dev.fluttercommunity.plus/share/success';
      };
      expect(
        await backend.shareFile(bytes, 'f.csv', 'text/csv'),
        ShareStatus.shared,
      );
      final args = seen!.arguments as Map;
      expect((args['paths'] as List).single as String, endsWith('f.csv'));
      expect((args['mimeTypes'] as List).single, 'text/csv');
      onShare = (_) => throw PlatformException(code: 'none');
      expect(
        await backend.shareFile(bytes, 'f.csv', 'text/csv'),
        ShareStatus.unavailable,
      );
    });

    test('clipboard, download and save go to their targets', () async {
      final saved = <String>[];
      final backend = PluginShareBackend(
        saveFile: (name, data) async {
          saved.add('$name:${data.length}');
          return '/d/$name';
        },
      );
      await backend.copyToClipboard('hallo');
      expect(clipboard, <String>['hallo']);
      expect(
        () => backend.download('a', bytes, 'text/plain'),
        throwsUnsupportedError,
      );
      expect(await backend.saveToDownloads('a.csv', bytes), '/d/a.csv');
      expect(saved, <String>['a.csv:3']);
    });

    test('the default save target is the real download delivery', () {
      // Only the wiring is checked; nothing is written.
      const backend = PluginShareBackend();
      expect(backend.saveFile, isNotNull);
    });

    test('the save dialog writes where the user chose, or nothing', () async {
      const backend = PluginShareBackend();
      onSelect = (_) => null;
      expect(await backend.saveWithDialog('f.csv', bytes), isNull);
      final target = '${temp.path}${Platform.pathSeparator}chosen.csv';
      onSelect = (_) => target;
      expect(await backend.saveWithDialog('f.csv', bytes), target);
      expect(await File(target).readAsBytes(), bytes);
    });

    test('launch reports whether the link opened', () async {
      const backend = PluginShareBackend();
      expect(await backend.launch(Uri.parse('https://linefm.de')), isTrue);
      onLaunch = (_) => false;
      expect(await backend.launch(Uri.parse('https://linefm.de')), isFalse);
    });
  });
}
