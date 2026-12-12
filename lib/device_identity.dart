
 // device_identity.dart
// TVAllstream - BUILD 252 ANDROID
// Identificacao persistente do aparelho - 6 grupos.

import 'dart:io';
import 'dart:convert';

import 'package:android_id/android_id.dart';
import 'package:crypto/crypto.dart';

class DeviceIdentity {
  DeviceIdentity._();

  static String? _cachedMac;

  static const AndroidId _androidId = AndroidId();

  static Future<String?> getFixedMac() async {
    if (!Platform.isAndroid) {
      return null;
    }

    if (_cachedMac != null) {
      return _cachedMac;
    }

    try {
      final rawId = await _androidId.getId().timeout(
        const Duration(seconds: 10),
      );

      if (rawId == null || rawId.trim().isEmpty) {
        return null;
      }

      final id = rawId.trim().toLowerCase();

      if (!RegExp(r'^[0-9a-f]{1,16}$').hasMatch(id)) {
        return null;
      }

      if (RegExp(r'^0+$').hasMatch(id) ||
          RegExp(r'^f+$').hasMatch(id) ||
          id == '9774d56d682e549c') {
        return null;
      }

      final bytes = utf8.encode(
        'TVAllstream:Android:$id',
      );

      final hash = sha256.convert(bytes);

      final mac = hash.bytes
          .take(6)
          .map(
            (byte) => byte
                .toRadixString(16)
                .padLeft(2, '0'),
          )
          .join(':');

      final validMac = RegExp(
        r'^[0-9a-f]{2}(:[0-9a-f]{2}){5}$',
      );

      if (!validMac.hasMatch(mac)) {
        return null;
      }

      _cachedMac = mac;

      return mac;
    } catch (_) {
      return null;
    }
  }
}
