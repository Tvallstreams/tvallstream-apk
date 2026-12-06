// device_identity.dart
// TVAllstream - BUILD 228 WINDOWS
// Identificacao permanente do aparelho.

import 'dart:io';

class DeviceIdentity {
  DeviceIdentity._();

  static String? _cachedMac;

  static Future<String?> getFixedMac() async {
    if (!Platform.isWindows) {
      return null;
    }

    if (_cachedMac != null) {
      return _cachedMac;
    }

    const script = r'''
$ErrorActionPreference = 'Stop'

$uuid = (Get-CimInstance Win32_ComputerSystemProduct).UUID

if ([string]::IsNullOrWhiteSpace($uuid)) {
    exit 1
}

$uuid = $uuid.Trim().ToUpperInvariant()

if ($uuid -notmatch '^[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$') {
    exit 2
}

if ($uuid -eq '00000000-0000-0000-0000-000000000000' -or
    $uuid -eq 'FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF') {
    exit 3
}

$sha = [System.Security.Cryptography.SHA256]::Create()

try {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes("TVAllstream:$uuid")
    $hash = $sha.ComputeHash($bytes)

    $mac = ($hash[0..7] | ForEach-Object {
        $_.ToString("x2")
    }) -join ":"

    Write-Output $mac
}
finally {
    $sha.Dispose()
}
''';

    Process? process;

    try {
      final running = await Process.start(
        'powershell.exe',
        [
          '-NoLogo',
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          script,
        ],
        runInShell: false,
      );

      process = running;

      final results = await Future.wait<Object>([
        running.stdout
            .transform(SystemEncoding().decoder)
            .join(),
        running.stderr.drain<void>().then<Object>(
          (_) => '',
        ),
        running.exitCode,
      ]).timeout(const Duration(seconds: 15));

      if (results[2] != 0) {
        return null;
      }

      final mac = results[0]
          .toString()
          .trim()
          .toLowerCase();

      final validMac = RegExp(
        r'^[0-9a-f]{2}(:[0-9a-f]{2}){7}$',
      );

      if (!validMac.hasMatch(mac)) {
        return null;
      }

      _cachedMac = mac;

      return mac;
    } catch (_) {
      process?.kill();
      return null;
    }
  }
}
