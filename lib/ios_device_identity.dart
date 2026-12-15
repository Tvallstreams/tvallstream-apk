// TVAllstream - BUILD 256 iOS TEST 01.
// App-scoped identifier, NOT a hardware MAC or a device fingerprint.
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

class IosDeviceIdentity {
  IosDeviceIdentity({
    required Future<String?> Function() readSeed,
    required Future<void> Function(String) writeSeed,
    required Future<bool> Function() hasPriorIdentity,
    required Future<void> Function() markIdentity,
    String Function()? generateSeed,
  })  : _readSeed = readSeed,
        _writeSeed = writeSeed,
        _hasPriorIdentity = hasPriorIdentity,
        _markIdentity = markIdentity,
        _generateSeed = generateSeed ?? _secureSeed;

  final Future<String?> Function() _readSeed;
  final Future<void> Function(String) _writeSeed;
  final Future<bool> Function() _hasPriorIdentity;
  final Future<void> Function() _markIdentity;
  final String Function() _generateSeed;
  Future<String?>? _pending;
  String? _cached;

  static String _secureSeed() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  static bool _validSeed(String value) =>
      RegExp(r'^[0-9a-f]{64}$').hasMatch(value) &&
      !RegExp(r'^(0+|f+)$').hasMatch(value);

  Future<String?> getMac() async {
    if (_cached != null) return _cached;
    final pending = _pending;
    if (pending != null) return pending;
    final operation = _load();
    _pending = operation;
    try {
      return await operation;
    } finally {
      _pending = null;
    }
  }

  Future<String?> _load() async {
    try {
      var seed = await _readSeed();
      if (seed == null) {
        // An existing session or installation marker forbids silent rebinding.
        if (await _hasPriorIdentity()) return null;
        seed = _generateSeed();
        if (!_validSeed(seed)) return null;
        await _writeSeed(seed);
        if (await _readSeed() != seed) return null;
      }
      // Empty, corrupt or unreadable data is NOT a new installation.
      if (!_validSeed(seed)) return null;
      await _markIdentity();
      final digest = sha256.convert(utf8.encode('TVAllstream:iOS:v1:$seed'));
      _cached = digest.bytes
          .take(6)
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join(':');
      return _cached;
    } catch (_) {
      // Never derive a replacement from a transient Keychain failure.
      return null;
    }
  }
}
