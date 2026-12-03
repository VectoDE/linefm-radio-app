import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/storage/screenshot_prefs_dir_io.dart';
import 'package:shared_preferences_platform_interface/types.dart';

/// Own preferences file of desktop screenshot builds.
void main() {
  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('linefm_shot_prefs');
    file = File(
      [dir.path, 'sub', 'shared_preferences.json'].join(Platform.pathSeparator),
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('values survive a new instance on the same file', () async {
    final store = FileSharedPreferencesStore(file);
    expect(await store.getAll(), isEmpty);
    await store.setValue('Bool', 'flutter.consent', true);
    await store.setValue('Double', 'flutter.volume', 0.5);
    await store.setValue('Int', 'flutter.count', 3);
    await store.setValue('String', 'flutter.last', 'linefm');
    await store.setValue('StringList', 'flutter.list', <String>['a', 'b']);
    expect(file.existsSync(), isTrue);

    final reopened = FileSharedPreferencesStore(file);
    expect(await reopened.getAll(), <String, Object>{
      'flutter.consent': true,
      'flutter.volume': 0.5,
      'flutter.count': 3,
      'flutter.last': 'linefm',
      'flutter.list': <String>['a', 'b'],
    });
  });

  test('remove and clear only touch matching keys', () async {
    final store = FileSharedPreferencesStore(file);
    await store.setValue('String', 'flutter.a', 'x');
    await store.setValue('String', 'flutter.b', 'y');
    await store.setValue('String', 'other.c', 'z');
    await store.remove('flutter.a');
    expect((await store.getAll()).keys, <String>['flutter.b']);

    await store.clearWithParameters(
      ClearParameters(
        filter: PreferencesFilter(
          prefix: 'flutter.',
          allowList: <String>{'flutter.none'},
        ),
      ),
    );
    expect((await store.getAll()).keys, <String>['flutter.b']);

    await store.clear();
    expect(await store.getAll(), isEmpty);
    final all = await store.getAllWithParameters(
      GetAllParameters(filter: PreferencesFilter(prefix: '')),
    );
    expect(all, <String, Object>{'other.c': 'z'});
  });

  test('an unreadable file starts empty instead of failing', () async {
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('{not json');
    final store = FileSharedPreferencesStore(file);
    expect(await store.getAll(), isEmpty);
    await store.setValue('String', 'flutter.a', 'x');
    expect(await FileSharedPreferencesStore(file).getAll(), <String, Object>{
      'flutter.a': 'x',
    });
  });

  test('a write that cannot reach the disk reports false', () async {
    // A directory in place of the file makes every write fail.
    Directory(file.path).createSync(recursive: true);
    final store = FileSharedPreferencesStore(file);
    expect(await store.setValue('String', 'flutter.a', 'x'), isFalse);
  });

  test('uses its own folder name', () {
    expect(screenshotDataFolder, 'screenshot-mode');
  });
}
