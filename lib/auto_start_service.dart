import 'dart:io';
import 'package:flutter/services.dart';

class AutoStartService {
  const AutoStartService();

  static const _channel = MethodChannel('com.example.tvallstream/autostart');

  Future<bool> read() async {
    if (!Platform.isAndroid) return false;

    final enabled = await _channel.invokeMethod<bool>('getEnabled');

    return enabled ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('Android only');
    }

    final saved = await _channel.invokeMethod<bool>('setEnabled', {
      'enabled': enabled,
    });

    if (saved != true) {
      throw StateError('Auto start preference not saved');
    }
  }
}
