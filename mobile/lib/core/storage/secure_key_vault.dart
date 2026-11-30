/// Hardware-encrypted API Key Vault (Android Keystore) & Saved Personal Portrait storage.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class SecureKeyVault {
  SecureKeyVault({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  static const String _keysStorageKey = 'promptcraft_gemini_api_keys_v2';
  static const String _quotaStorageKey = 'prompt_gemini_daily_quota_v1';
  static const String _deviceIdStorageKey = 'prompt_gemini_anon_device_id_v1';
  final FlutterSecureStorage _storage;

  /// Reads or generates a random, privacy-safe anonymous device identifier
  /// used strictly for daily free quota synchronization and anonymous counts.
  Future<String> readOrCreateAnonymousDeviceId() async {
    try {
      final existing = await _storage.read(key: _deviceIdStorageKey);
      if (existing != null && existing.trim().length >= 12) {
        return existing.trim();
      }
    } catch (_) {}

    final rng = Random.secure();
    final buf = StringBuffer('pg_');
    for (var i = 0; i < 24; i++) {
      buf.write(rng.nextInt(16).toRadixString(16));
    }
    final generated = buf.toString();
    try {
      await _storage.write(key: _deviceIdStorageKey, value: generated);
    } catch (_) {}
    return generated;
  }

  /// Reads the hardware-encrypted daily quota record (`dayKey`, `used`).
  Future<({String dayKey, int used})?> readQuotaRecord() async {
    try {
      final raw = await _storage.read(key: _quotaStorageKey);
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final dayKey = decoded['day']?.toString() ?? '';
        final usedVal = decoded['used'];
        final used = usedVal is int ? usedVal : int.tryParse('$usedVal') ?? 0;
        if (dayKey.isNotEmpty) {
          return (dayKey: dayKey, used: used.clamp(0, 999));
        }
      }
    } catch (_) {}
    return null;
  }

  /// Writes the hardware-encrypted daily quota record (`dayKey`, `used`).
  Future<void> writeQuotaRecord(String dayKey, int used) async {
    try {
      await _storage.write(
        key: _quotaStorageKey,
        value: jsonEncode(<String, Object>{
          'day': dayKey,
          'used': used.clamp(0, 999),
        }),
      );
    } catch (_) {}
  }

  Future<List<String>> readApiKeys() async {
    try {
      final raw = await _storage.read(key: _keysStorageKey);
      if (raw == null || raw.trim().isEmpty) return <String>[];
      final decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        final seen = <String>{};
        final out = <String>[];
        for (final item in decoded) {
          final k = item.toString().trim();
          if (k.isNotEmpty && seen.add(k)) {
            out.add(k);
          }
        }
        return out;
      }
    } catch (_) {
      // Fallback safely if corrupted/reset
    }
    return <String>[];
  }

  Future<void> writeApiKeys(List<String> keys) async {
    final seen = <String>{};
    final clean = <String>[];
    for (final raw in keys) {
      final k = raw.trim();
      if (k.isNotEmpty && seen.add(k)) {
        clean.add(k);
      }
    }
    await _storage.write(key: _keysStorageKey, value: jsonEncode(clean));
  }

  /// Private local path for the user's saved default portrait (Identity Studio).
  Future<File> _portraitFile() async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(dir.path, 'identity_vault'));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    return File(p.join(folder.path, 'default_portrait.jpg'));
  }

  Future<Uint8List?> readSavedPortrait() async {
    try {
      final file = await _portraitFile();
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) return bytes;
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveDefaultPortrait(Uint8List bytes) async {
    final file = await _portraitFile();
    await file.writeAsBytes(bytes, flush: true);
  }

  Future<void> deleteDefaultPortrait() async {
    try {
      final file = await _portraitFile();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
