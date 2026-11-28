/// Native Android Platform Channel Bridge + Share Sheet & External Launcher Helpers.
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_constants.dart';

class NativeAndroidBridge {
  static const MethodChannel _channel =
      MethodChannel('com.byteahmed.promptcraft/native');

  /// Reads an image directly from Android's ClipboardManager (Gboard/Samsung/Chrome).
  static Future<({Uint8List bytes, String mime})?> getClipboardImage() async {
    if (!Platform.isAndroid) return null;
    try {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('getClipboardImage');
      if (result == null) return null;
      final bytes = result['bytes'];
      final mime = result['mime']?.toString() ?? 'image/png';
      if (bytes is Uint8List && bytes.isNotEmpty) {
        return (bytes: bytes, mime: mime);
      }
    } catch (_) {}
    return null;
  }

  /// Launches the installed Google Gemini Android app, falling back cleanly to web.
  static Future<void> openGeminiApp() async {
    if (Platform.isAndroid) {
      try {
        final launched =
            await _channel.invokeMethod<bool>('launchGeminiApp') ?? false;
        if (launched) return;
      } catch (_) {}
    }
    await openUrl(geminiWebAppUrl);
  }

  /// Opens any external HTTPS / WhatsApp / Telegram URL cleanly.
  static Future<void> openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      await launchUrl(uri, mode: LaunchMode.platformDefault);
    }
  }

  /// Shares prompt text via Android native Share Sheet (`share_plus` v13+ API).
  static Future<void> sharePromptText(String prompt) async {
    final clean = prompt.trim();
    if (clean.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(
        text: clean,
        subject: 'PromptCraft Gemini Prompt',
      ),
    );
  }

  /// Writes a `.txt` prompt file into cache and shares/exports it cleanly.
  static Future<void> exportPromptAsTxt(
    String prompt, {
    String prefix = 'promptcraft',
  }) async {
    final clean = prompt.trim();
    if (clean.isEmpty) return;
    final dir = await getTemporaryDirectory();
    final code = 10000 + Random().nextInt(89999);
    final file = File(p.join(dir.path, '${prefix}_$code.txt'));
    await file.writeAsString(clean, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: 'text/plain')],
        subject: '${prefix}_$code.txt',
      ),
    );
  }
}
