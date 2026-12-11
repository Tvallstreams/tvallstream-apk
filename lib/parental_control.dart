// parental_control.dart - BUILD 245 ANDROID
// TVAllstream - Parental control and adult protection.

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ParentalControl extends ChangeNotifier {
  ParentalControl._();

  static final ParentalControl instance = ParentalControl._();

  static const _storage = FlutterSecureStorage();
  static const _storageKey = 'tvallstream_parental_v1';

  bool _loaded = false;
  bool _enabled = false;

  String _salt = '';
  String _pinHash = '';

  final Set<String> _blockedCategories = {};

  int _failedAttempts = 0;
  DateTime? _lockedUntil;

  bool get loaded => _loaded;
  bool get enabled => _enabled;

  Set<String> get blockedCategories =>
      Set<String>.unmodifiable(_blockedCategories);

  bool get temporarilyLocked =>
      _lockedUntil != null &&
      DateTime.now().isBefore(_lockedUntil!);

  String _newSalt() {
    final random = Random.secure();

    return base64UrlEncode(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
  }

  String _hash(String pin, String salt) {
    return sha256.convert(
      utf8.encode('$salt:$pin'),
    ).toString();
  }

  bool _validPin(String pin) {
    return RegExp(r'^[0-9]{4}$').hasMatch(pin);
  }

  Future<void> load() async {
    if (_loaded) return;

    final raw = await _storage.read(key: _storageKey);

    if (raw == null) {
      _salt = _newSalt();
      _pinHash = _hash('0000', _salt);
      _enabled = false;

      await _save();
    } else {
      final data = jsonDecode(raw) as Map<String, dynamic>;

      _salt = data['salt'] as String;
      _pinHash = data['pinHash'] as String;

      if (_salt.isEmpty ||
          !RegExp(r'^[0-9a-f]{64}$').hasMatch(_pinHash)) {
        throw StateError('Invalid parental control data.');
      }

      _enabled = data['enabled'] == true;

      _blockedCategories
        ..clear()
        ..addAll(
          List<String>.from(data['blockedCategories'] ?? []),
        );

      _failedAttempts =
          (data['failedAttempts'] as int?) ?? 0;

      _lockedUntil = DateTime.tryParse(
        (data['lockedUntil'] ?? '').toString(),
      );
    }

    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    await _storage.write(
      key: _storageKey,
      value: jsonEncode({
        'salt': _salt,
        'pinHash': _pinHash,
        'enabled': _enabled,
        'blockedCategories': _blockedCategories.toList(),
        'failedAttempts': _failedAttempts,
        'lockedUntil': _lockedUntil?.toIso8601String(),
      }),
    );
  }

  Future<bool> verifyPin(String pin) async {
    if (!_loaded || temporarilyLocked || !_validPin(pin)) {
      return false;
    }

    final valid = _hash(pin, _salt) == _pinHash;

    if (valid) {
      _failedAttempts = 0;
      _lockedUntil = null;
    } else {
      _failedAttempts++;

      if (_failedAttempts >= 5) {
        _lockedUntil = DateTime.now().add(
          const Duration(minutes: 1),
        );

        _failedAttempts = 0;
      }
    }

    await _save();
    notifyListeners();

    return valid;
  }

  Future<bool> changePin(
    String currentPin,
    String newPin,
  ) async {
    if (!_validPin(newPin)) return false;

    if (!await verifyPin(currentPin)) return false;

    final oldSalt = _salt;
    final oldHash = _pinHash;

    _salt = _newSalt();
    _pinHash = _hash(newPin, _salt);

    try {
      await _save();
    } catch (_) {
      _salt = oldSalt;
      _pinHash = oldHash;
      rethrow;
    }

    notifyListeners();
    return true;
  }

  Future<bool> setEnabled(
    bool value,
    String pin,
  ) async {
    if (!await verifyPin(pin)) return false;

    final previous = _enabled;
    _enabled = value;

    try {
      await _save();
    } catch (_) {
      _enabled = previous;
      rethrow;
    }

    notifyListeners();
    return true;
  }

  String categoryKey(
    String section,
    String categoryId,
  ) {
    return '$section:$categoryId';
  }

  Future<bool> setCategoryBlocked({
    required String section,
    required String categoryId,
    required bool blocked,
    required String pin,
  }) async {
    if (!await verifyPin(pin)) return false;

    final key = categoryKey(section, categoryId);
    final wasBlocked = _blockedCategories.contains(key);

    if (blocked) {
      _blockedCategories.add(key);
    } else {
      _blockedCategories.remove(key);
    }

    try {
      await _save();
    } catch (_) {
      if (wasBlocked) {
        _blockedCategories.add(key);
      } else {
        _blockedCategories.remove(key);
      }
      rethrow;
    }

    notifyListeners();
    return true;
  }

  bool isAdultContent({
    String categoryName = '',
    String contentName = '',
    bool providerAdult = false,
  }) {
    if (providerAdult) return true;

    final text = '$categoryName $contentName'.toLowerCase();

    final adultPattern = RegExp(
      r'18\s*\+|\+\s*18|'
      r'\b(xxx|adult|adults|adulto|adultos|'
      r'adulte|adultes|porn|porno|pornografia|'
      r'erotic|erotica|erótico|erótica)\b',
      caseSensitive: false,
    );

    return adultPattern.hasMatch(text);
  }

  bool requiresPin({
    required String section,
    required String categoryId,
    String categoryName = '',
    String contentName = '',
    bool providerAdult = false,
  }) {
    // Never allow unverified access before loading.
    if (!_loaded) return true;

    // Adult protection remains independent and active.
    if (isAdultContent(
      categoryName: categoryName,
      contentName: contentName,
      providerAdult: providerAdult,
    )) {
      return true;
    }

    // General parental restrictions.
    return _enabled &&
        _blockedCategories.contains(
          categoryKey(section, categoryId),
        );
  }
}
