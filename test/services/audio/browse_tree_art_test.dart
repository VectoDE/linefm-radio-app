import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/services/audio/browse_tree.dart';

const Station _bundled = Station(
  slug: 'bundled',
  displayName: 'Bundled',
  color: Color(0xFF123456),
  logoUrl: 'https://cdn.example/bundled.png',
  logoAsset: 'images/stations/bundled.png',
);

const Station _remoteOnly = Station(
  slug: 'remote',
  displayName: 'Remote',
  color: Color(0xFF123456),
  logoUrl: 'https://cdn.example/remote.png',
);

const Station _emptyAsset = Station(
  slug: 'empty',
  displayName: 'Empty',
  color: Color(0xFF123456),
  logoUrl: 'https://cdn.example/empty.png',
  logoAsset: '',
);

void main() {
  group('station art on the web', () {
    test('uses the bundled logo from the own origin', () {
      expect(
        BrowseTree.defaultArt(_bundled, web: true),
        Uri.parse('assets/images/stations/bundled.png'),
      );
    });

    test('falls back to the network logo without a bundled one', () {
      expect(
        BrowseTree.defaultArt(_remoteOnly, web: true),
        Uri.parse(_remoteOnly.logoUrl),
      );
      expect(
        BrowseTree.defaultArt(_emptyAsset, web: true),
        Uri.parse(_emptyAsset.logoUrl),
      );
    });
  });

  test('outside the web the logo comes from the network', () {
    expect(
      BrowseTree.defaultArt(_bundled, web: false),
      Uri.parse(_bundled.logoUrl),
    );
  });
}
