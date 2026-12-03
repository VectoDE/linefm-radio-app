import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/artwork/cover_disk_cache_io.dart';

/// Forwards to a real file and fails the operations that are switched on.
/// Everything else is a bug in the test (noSuchMethod throws).
class _ProxyFile implements File {
  _ProxyFile(
    this.inner, {
    this.failRead = false,
    this.failSetModified = false,
    this.failWrite = false,
    this.failRename = false,
    this.failDelete = false,
  });

  final File inner;
  final bool failRead;
  final bool failSetModified;
  final bool failWrite;
  final bool failRename;
  final bool failDelete;

  FileSystemException _error(String op) =>
      FileSystemException(op, inner.path, const OSError('test', 5));

  @override
  String get path => inner.path;

  @override
  bool existsSync() => inner.existsSync();

  @override
  FileStat statSync() => inner.statSync();

  @override
  Future<Uint8List> readAsBytes() async {
    if (failRead) throw _error('read');
    return inner.readAsBytes();
  }

  @override
  Future<dynamic> setLastModified(DateTime time) async {
    if (failSetModified) throw _error('setLastModified');
    return inner.setLastModified(time);
  }

  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) async {
    if (failWrite) throw _error('write');
    await inner.writeAsBytes(bytes, mode: mode, flush: flush);
    return this;
  }

  @override
  Future<File> rename(String newPath) async {
    if (failRename) throw _error('rename');
    return inner.rename(newPath);
  }

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    if (failDelete) throw _error('delete');
    return inner.delete(recursive: recursive);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Directory with a real folder behind it; listing and deleting can fail, and
/// listed files can be wrapped.
class _ProxyDirectory implements Directory {
  _ProxyDirectory(
    this.inner, {
    this.failList = false,
    this.failDelete = false,
    this.wrap,
  });

  final Directory inner;
  final bool failList;
  final bool failDelete;
  final File Function(File file)? wrap;

  @override
  String get path => inner.path;

  @override
  bool existsSync() => inner.existsSync();

  @override
  Future<Directory> create({bool recursive = false}) async {
    await inner.create(recursive: recursive);
    return this;
  }

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) {
    if (failList) {
      return Stream<FileSystemEntity>.error(
        const FileSystemException('list', 'x', OSError('test', 5)),
      );
    }
    return inner
        .list(recursive: recursive, followLinks: followLinks)
        .map((e) => e is File && wrap != null ? wrap!(e) : e);
  }

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    if (failDelete) {
      throw const FileSystemException('delete', 'x', OSError('test', 5));
    }
    return inner.delete(recursive: recursive);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Uint8List _bytes(int n) => Uint8List.fromList(List<int>.filled(n, 7));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const paths = MethodChannel('plugins.flutter.io/path_provider');

  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('linefm_cover');
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(paths, null);
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  group('openCoverDiskCache', () {
    test('opens <cache folder>/covers', () async {
      messenger.setMockMethodCallHandler(paths, (call) async => tmp.path);
      final cache = await openCoverDiskCache();
      expect(cache, isA<FileCoverDiskCache>());
      expect(
        (cache! as FileCoverDiskCache).directory.path,
        '${tmp.path}${Platform.pathSeparator}covers',
      );
    });

    test('screenshot builds use their own folder', () {
      final sep = Platform.pathSeparator;
      expect(
        coverCacheFolder('/c', screenshot: true),
        '/c${sep}screenshot-mode${sep}covers',
      );
      expect(coverCacheFolder('/c'), '/c${sep}covers');
    });

    test('no cache folder: null, covers load from the network only', () async {
      messenger.setMockMethodCallHandler(
        paths,
        (call) async => throw PlatformException(code: 'none'),
      );
      expect(await openCoverDiskCache(), isNull);
    });
  });

  group('FileCoverDiskCache failures', () {
    Future<T> inZone<T>(
      Future<T> Function() body,
      File Function(File real) wrap,
    ) => IOOverrides.runZoned(
      body,
      createFile: (path) => wrap(Zone.root.run(() => File(path))),
    );

    test('an empty file is a miss', () async {
      final cache = FileCoverDiskCache(Directory(tmp.path));
      await cache.write('u', _bytes(4));
      final file = tmp.listSync().whereType<File>().single;
      await file.writeAsBytes(<int>[]);
      expect(await cache.read('u'), isNull);
    });

    test('a read error is a miss', () async {
      final cache = FileCoverDiskCache(Directory(tmp.path));
      await cache.write('u', _bytes(4));
      final result = await inZone(
        () => cache.read('u'),
        (real) => _ProxyFile(real, failRead: true),
      );
      expect(result, isNull);
    });

    test('a failing timestamp refresh still returns the bytes', () async {
      final cache = FileCoverDiskCache(Directory(tmp.path));
      await cache.write('u', _bytes(4));
      final result = await inZone(
        () => cache.read('u'),
        (real) => _ProxyFile(real, failSetModified: true),
      );
      expect(result, _bytes(4));
    });

    test('write errors are swallowed, nothing is cached', () async {
      final cache = FileCoverDiskCache(Directory(tmp.path));
      await inZone(
        () => cache.write('u', _bytes(4)),
        (real) => _ProxyFile(real, failWrite: true),
      );
      expect(await cache.read('u'), isNull);
      await inZone(
        () => cache.write('v', _bytes(4)),
        (real) => _ProxyFile(real, failRename: true),
      );
      expect(await cache.read('v'), isNull);
    });

    test('writing the same URL again replaces the file', () async {
      final cache = FileCoverDiskCache(Directory(tmp.path));
      await cache.write('u', _bytes(4));
      await cache.write('u', _bytes(6));
      expect(await cache.read('u'), _bytes(6));
    });

    test('lowering the limit survives a failing eviction', () async {
      final cache = FileCoverDiskCache(
        _ProxyDirectory(tmp, failList: true),
        maxBytes: 100,
      );
      await cache.setMaxBytes(10);
      expect(cache.maxBytes, 10);
    });

    test('evict without a folder does nothing', () async {
      final cache = FileCoverDiskCache(
        Directory('${tmp.path}${Platform.pathSeparator}missing'),
      );
      await cache.evict();
    });

    test('evict skips sub folders and files that cannot be deleted', () async {
      final oldest = File('${tmp.path}${Platform.pathSeparator}a.img')
        ..writeAsBytesSync(_bytes(10))
        ..setLastModifiedSync(DateTime(2020));
      File('${tmp.path}${Platform.pathSeparator}b.img')
        ..writeAsBytesSync(_bytes(10))
        ..setLastModifiedSync(DateTime(2021));
      Directory('${tmp.path}${Platform.pathSeparator}sub').createSync();
      final cache = FileCoverDiskCache(
        _ProxyDirectory(
          tmp,
          wrap: (file) =>
              _ProxyFile(file, failDelete: file.path == oldest.path),
        ),
        maxBytes: 12,
      );
      await cache.evict();
      // a.img is stuck, b.img goes, the total is still above the limit.
      expect(oldest.existsSync(), isTrue);
      expect(
        File('${tmp.path}${Platform.pathSeparator}b.img').existsSync(),
        isFalse,
      );
    });

    test('clear errors are swallowed', () async {
      final cache = FileCoverDiskCache(_ProxyDirectory(tmp, failDelete: true));
      await cache.clear();
      expect(tmp.existsSync(), isTrue);
    });
  });
}
