/// Hardware-encrypted API Key Vault (Android Keystore) & Saved Personal Portrait storage.
library;

import 'dart:convert';
import 'dart:io';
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
  final FlutterSecureStorage _storage;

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
