/// Throwaway Ed25519 key for updater tests. It signs test checksum files
/// only and has nothing to do with the release key pinned in the app.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// Fixed test seed (not secret, never used outside tests).
final List<int> _testSeed = List<int>.generate(32, (i) => (i * 7 + 3) % 256);

/// Raw public key that belongs to [_testSeed].
final List<int> testUpdatePublicKey = base64Decode(
  'dVxMuSVsp83ErP3Gz+7ahJAX5bn5UU6ZGRvWfgsNQnY=',
);

/// A second, unrelated public key for the wrong-key case.
final List<int> otherUpdatePublicKey = base64Decode(
  'slzPUHLxEYuOEw4fPaIcvw69Kkwc1Yj9pMEYceouR+k=',
);

/// Raw 64-byte Ed25519 signature of [message] with the test key.
Future<List<int>> signWithTestKey(List<int> message) async {
  final algorithm = Ed25519();
  final keyPair = await algorithm.newKeyPairFromSeed(_testSeed);
  final signature = await algorithm.sign(message, keyPair: keyPair);
  return signature.bytes;
}
