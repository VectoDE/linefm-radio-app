/// Fake GitHub for updater tests: release listings, the redirect to the
/// download host and the files there, signed with the throwaway test key.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';

import 'update_signing_fixture.dart';

const String fakeDl =
    'https://github.com/VectoDE/linefm-radio-app/releases/download';

SemVer v(String s) => SemVer.tryParse(s)!;

class MemorySink implements DownloadSink {
  final List<int> bytes = <int>[];
  bool closed = false;
  bool discarded = false;

  @override
  void add(List<int> chunk) => bytes.addAll(chunk);

  @override
  Future<String> close() async {
    closed = true;
    return 'memory';
  }

  @override
  Future<void> discard() async {
    discarded = true;
    bytes.clear();
  }
}

Map<String, Object?> fakeRelease(
  String version, {
  int? installerSize,
  String host = 'github.com',
  bool draft = false,
  bool signed = true,
}) => <String, Object?>{
  'tag_name': 'v$version',
  'draft': draft,
  'html_url':
      'https://github.com/VectoDE/linefm-radio-app/releases/tag/v$version',
  'assets': <Object?>[
    <String, Object?>{
      'name': 'linefm-radio-$version-windows-x64-setup.exe',
      'browser_download_url':
          'https://$host/VectoDE/linefm-radio-app/releases/download/v$version/'
          'linefm-radio-$version-windows-x64-setup.exe',
      'size': installerSize ?? fakeInstaller.length,
    },
    <String, Object?>{
      'name': 'SHA256SUMS.txt',
      'browser_download_url': '$fakeDl/v$version/SHA256SUMS.txt',
      'size': 200,
    },
    if (signed)
      <String, Object?>{
        'name': 'SHA256SUMS.txt.sig',
        'browser_download_url': '$fakeDl/v$version/SHA256SUMS.txt.sig',
        'size': 64,
      },
  ],
};

final List<int> fakeInstaller = utf8.encode('installer payload ' * 50);

/// Fake GitHub: the API listing, release files under github.com that
/// redirect once to the download host, and the files there.
MockClient fakeGithub({
  required List<Map<String, Object?>> releases,
  List<int>? installerBody,
  String? sums,
  String? signedSums,
  List<int>? signature,
  String redirectHost = 'release-assets.githubusercontent.com',
  String redirectScheme = 'https',
  List<Uri>? seen,
}) => MockClient((request) async {
  seen?.add(request.url);
  final url = request.url;
  if (url.host == 'api.github.com') {
    return http.Response(jsonEncode(releases), 200);
  }
  if (url.host == 'github.com') {
    final name = url.pathSegments.last;
    return http.Response(
      '',
      302,
      headers: <String, String>{
        'location': '$redirectScheme://$redirectHost/blob/$name',
      },
    );
  }
  if (url.host == redirectHost) {
    final name = url.pathSegments.last;
    final text =
        sums ??
        '${sha256.convert(fakeInstaller)}  '
            'linefm-radio-0.3.0-windows-x64-setup.exe\n';
    if (name == 'SHA256SUMS.txt') return http.Response(text, 200);
    if (name == 'SHA256SUMS.txt.sig') {
      return http.Response.bytes(
        signature ?? await signWithTestKey(utf8.encode(signedSums ?? text)),
        200,
      );
    }
    return http.Response.bytes(installerBody ?? fakeInstaller, 200);
  }
  return http.Response('not found', 404);
});

UpdateService fakeService(http.Client client, {Uri? api, List<int>? key}) =>
    UpdateService(
      client,
      api: api,
      publicKeys: key == null
          ? <List<int>>[testUpdatePublicKey]
          : <List<int>>[key],
    );

Future<UpdateCandidate?> checkUpdate(
  UpdateService s, {
  String running = '0.2.0',
  UpdateChannel channel = UpdateChannel.auto,
}) => s.check(
  running: v(running),
  channel: channel,
  target: DesktopTarget.windows,
);
