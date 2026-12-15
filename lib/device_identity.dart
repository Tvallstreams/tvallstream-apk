
 // device_identity.dart
// TVAllstream - BUILD 252 ANDROID
// Identificacao persistente do aparelho - 6 grupos.

import 'dart:io';
import 'dart:convert';

import 'package:android_id/android_id.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'ios_device_identity.dart';
import 'secure_session_storage.dart';

class DeviceIdentity {
  DeviceIdentity._();

  static String? _cachedMac;

  static const AndroidId _androidId = AndroidId();

  // Separate, device-only Keychain record. Do not sync or transfer it.
  static const _iosKey = 'tvallstream_ios_identity_seed_v1';
  static const _iosMarker = 'tvallstream_ios_identity_created_v1';
  static const _iosStorage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
  );
  static final _iosIdentity = IosDeviceIdentity(
    readSeed: () => _iosStorage.read(key: _iosKey),
    writeSeed: (seed) => _iosStorage.write(key: _iosKey, value: seed),
    hasPriorIdentity: () async {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_iosMarker) == true ||
          Supabase.instance.client.auth.currentSession != null ||
          Supabase.instance.client.auth.currentUser != null ||
          await SecureSessionStorage().hasAccessToken();
    },
    markIdentity: () async {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_iosMarker) != true &&
          !await prefs.setBool(_iosMarker, true)) {
        throw StateError('iOS identity marker could not be saved');
      }
    },
  );

  static Future<String?> getFixedMac() async {
    if (Platform.isIOS) return _iosIdentity.getMac();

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
