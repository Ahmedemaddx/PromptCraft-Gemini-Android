/// Native Android Platform Channel Bridge + Direct Gemini Prompt Launcher +
/// Native OS HTTPS Fallback + Share Sheet & External URL Helpers.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_constants.dart';

/// Outcome of launching Google Gemini with a generated prompt.
enum GeminiLaunchOutcome {
  appPrefilled,
  appClipboard,
  webFallback,
}

/// Outcome of launching the Android native APK package installer.
enum ApkInstallOutcome {
  started,
  permissionRequired,
  failed,
}

/// Result of a native Android `HttpURLConnection` fallback request.
class NativeHttpResponse {
  const NativeHttpResponse({
    this.statusCode,
    this.body = '',
    this.error,
  });

  final int? statusCode;
  final String body;
  final String? error;

  bool get hasHttpResponse => statusCode != null && error == null;
}

class NativeAndroidBridge {
  static const MethodChannel _channel =
      MethodChannel('com.byteahmed.promptcraft/native');

  /// Lightweight non-PII Android device metadata (model, SDK version, primary CPU ABI).
  static Future<({String model, int sdkInt, String abi})> getDeviceInfo() async {
    if (!Platform.isAndroid) {
      return (model: Platform.operatingSystem, sdkInt: 0, abi: 'arm64-v8a');
    }
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('getDeviceInfo');
      if (map != null) {
        return (
          model: map['model']?.toString() ?? '',
          sdkInt: map['sdkInt'] is int
              ? map['sdkInt'] as int
              : int.tryParse('${map['sdkInt']}') ?? 0,
          abi: map['abi']?.toString() ?? 'arm64-v8a',
        );
      }
    } catch (_) {}
    return (model: '', sdkInt: 0, abi: 'arm64-v8a');
  }

  /// Performs an HTTPS/HTTP request using Android's native `HttpURLConnection`
  /// on a background thread (respects carrier APN proxies, VPNs, Android Private DNS,
  /// and native Conscrypt TLS on older 32-bit Android phones).
  static Future<NativeHttpResponse> nativeHttpRequest({
    required String method,
    required String url,
    Map<String, String> headers = const <String, String>{},
    String? body,
    int timeoutMs = 60000,
  }) async {
    if (!Platform.isAndroid) {
      return const NativeHttpResponse(error: 'Not Android');
    }
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'nativeHttpRequest',
        <String, Object?>{
          'method': method.toUpperCase(),
          'url': url,
          'headers': headers,
          'body': body,
          'timeoutMs': timeoutMs,
        },
      );
      if (map == null) {
        return const NativeHttpResponse(error: 'Null native HTTP response');
      }
      final err = map['error']?.toString();
      if (err != null && err.isNotEmpty) {
        return NativeHttpResponse(error: err);
      }
      final rawCode = map['statusCode'];
      final code = rawCode is int ? rawCode : int.tryParse('$rawCode');
      return NativeHttpResponse(
        statusCode: code,
        body: map['body']?.toString() ?? '',
      );
    } catch (e) {
      return NativeHttpResponse(error: e.toString());
    }
  }

  /// Launches Android's native Package Installer for a downloaded update APK.
  static Future<ApkInstallOutcome> installApk(String filePath) async {
    if (!Platform.isAndroid || filePath.trim().isEmpty) {
      return ApkInstallOutcome.failed;
    }
    try {
      final res = await _channel.invokeMethod<String>(
        'installApk',
        <String, Object>{'path': filePath},
      );
      return switch (res) {
        'started' => ApkInstallOutcome.started,
        'permission_required' => ApkInstallOutcome.permissionRequired,
        _ => ApkInstallOutcome.failed,
      };
    } catch (_) {
      return ApkInstallOutcome.failed;
    }
  }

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

  /// Opens Google Gemini (native Android app first, web fallback if not installed),
  /// injects the generated prompt automatically via Android Intent when supported,
  /// always backs it up to the clipboard, and shows a floating system guidance Toast
  /// instructing the user to simply attach their photo and press Send.
  static Future<GeminiLaunchOutcome> openGeminiWithPrompt(
    String prompt, {
    required bool isArabic,
    bool isIdentityFusion = false,
  }) async {
    final clean = prompt.trim();
    if (clean.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: clean));
    }

    final toastPrefilled = isArabic
        ? (isIdentityFusion
            ? 'تم وضع البرومبت في Gemini ✨ ارفع صورتك ثم الصورة المطلوبة واضغط إرسال'
            : 'تم وضع البرومبت في Gemini ✨ ارفع الصورة فقط واضغط زر الإرسال')
        : (isIdentityFusion
            ? 'Prompt ready in Gemini ✨ Just attach both photos & press Send'
            : 'Prompt ready in Gemini ✨ Just attach your photo & press Send');

    final toastFallback = isArabic
        ? (isIdentityFusion
            ? 'تم نسخ البرومبت تلقائياً ✨ الصقه ثم ارفع صورتك والصورة المطلوبة واضغط إرسال'
            : 'تم نسخ البرومبت تلقائياً ✨ الصقه ثم ارفع الصورة فقط واضغط إرسال')
        : (isIdentityFusion
            ? 'Prompt copied ✨ Paste it, attach both photos & press Send'
            : 'Prompt copied ✨ Paste it, attach your photo & press Send');

    if (Platform.isAndroid) {
      try {
        final mode = await _channel.invokeMethod<String>(
          'openGeminiWithPrompt',
          <String, Object>{
            'prompt': clean,
            'toastPrefilled': toastPrefilled,
            'toastFallback': toastFallback,
          },
        );
        if (mode == 'app_prefilled') {
          return GeminiLaunchOutcome.appPrefilled;
        }
        if (mode == 'app_clipboard') {
          return GeminiLaunchOutcome.appClipboard;
        }
      } catch (_) {}
    }

    // Fallback to Gemini Web in external browser (prompt is already copied to clipboard)
    await openUrl(geminiWebAppUrl);
    if (Platform.isAndroid && clean.isNotEmpty) {
      try {
        await _channel.invokeMethod<void>(
          'showNativeToast',
          <String, Object>{'message': toastFallback},
        );
      } catch (_) {}
    }
    return GeminiLaunchOutcome.webFallback;
  }

  /// Legacy launcher without prompt text (opens Gemini app or web).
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
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme.isEmpty) return;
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
        subject: 'Prompt Gemini',
      ),
    );
  }
}
