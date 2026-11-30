/// Resilient Dual-Layer HTTP Transport for All Android Models (32-bit & 64-bit):
///
/// Layer 1: Dart `Dio` configured with an IPv4-first `connectionFactory` (avoids broken
///          IPv6 AAAA hangs on older 32-bit Android phones and routers while keeping full
///          strict TLS SNI + Dart's bundled modern Mozilla root store for Android 7.0+).
/// Layer 2: Automatic seamless fallback to Android's native `HttpURLConnection` bridge
///          when Dart's socket layer encounters carrier APN proxies, VPNs, Private DNS,
///          or chipset-specific TLS/socket issues.
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../media/native_bridge.dart';

/// Parsed JSON HTTP result returned by [resilientCloudJsonRequest].
class ResilientJsonResponse {
  const ResilientJsonResponse({
    required this.statusCode,
    required this.data,
    required this.rawBody,
  });

  final int statusCode;
  final Map<String, dynamic>? data;
  final String rawBody;

  bool get isOk => statusCode >= 200 && statusCode < 300;
}

Future<Socket> _connectFirstIpv4(
  List<InternetAddress> addrs,
  int port,
  Duration timeout,
) async {
  Object? lastErr;
  final limit = addrs.length > 2 ? 2 : addrs.length;
  for (var i = 0; i < limit; i++) {
    try {
      return await Socket.connect(addrs[i], port, timeout: timeout);
    } catch (e) {
      lastErr = e;
    }
  }
  throw lastErr ?? SocketException('Unable to connect to port $port');
}

/// IPv4-first `HttpClient.connectionFactory` with strict TLS SNI and dual-stack fallback.
Future<ConnectionTask<Socket>> ipv4FirstConnectionFactory(
  Uri uri,
  String? proxyHost,
  int? proxyPort,
) async {
  if (proxyHost != null && proxyPort != null) {
    return Socket.startConnect(proxyHost, proxyPort);
  }

  final port = uri.port == 0 ? (uri.scheme == 'https' ? 443 : 80) : uri.port;
  List<InternetAddress> ipv4Addrs = const <InternetAddress>[];
  try {
    ipv4Addrs = await InternetAddress.lookup(
      uri.host,
      type: InternetAddressType.IPv4,
    );
  } catch (_) {}

  if (ipv4Addrs.isEmpty) {
    // Fallback to OS default dual-stack lookup (supports IPv6-only NAT64 mobile carriers)
    if (uri.scheme == 'https') {
      return SecureSocket.startConnect(uri.host, port);
    }
    return Socket.startConnect(uri.host, port);
  }

  final rawFuture = _connectFirstIpv4(
    ipv4Addrs,
    port,
    const Duration(seconds: 18),
  );

  if (uri.scheme == 'https') {
    final Future<Socket> secureFuture = rawFuture.then(
      (raw) => SecureSocket.secure(raw, host: uri.host),
    );
    return ConnectionTask.fromSocket<Socket>(secureFuture, () {
      rawFuture.then<void>((s) => s.destroy(), onError: (Object _) {});
    });
  }

  return ConnectionTask.fromSocket<Socket>(rawFuture, () {
    rawFuture.then<void>((s) => s.destroy(), onError: (Object _) {});
  });
}

/// Builds a [Dio] instance hardened for 32-bit and older Android devices.
Dio createResilientDio({
  String baseUrl = '',
  Duration connectTimeout = const Duration(seconds: 22),
  Duration receiveTimeout = const Duration(seconds: 65),
  Duration sendTimeout = const Duration(seconds: 50),
  Map<String, Object>? headers,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      sendTimeout: sendTimeout,
      headers: headers ??
          const <String, Object>{
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
    ),
  );

  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () {
      final client = HttpClient()
        ..connectionTimeout = connectTimeout
        ..idleTimeout = const Duration(seconds: 15)
        ..connectionFactory = ipv4FirstConnectionFactory;
      return client;
    },
  );

  return dio;
}

bool _isTransportLevelFailure(DioException e) {
  if (CancelToken.isCancel(e)) return false;
  if (e.response != null) return false;
  return e.type == DioExceptionType.connectionError ||
      e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.receiveTimeout ||
      e.type == DioExceptionType.sendTimeout ||
      e.type == DioExceptionType.badCertificate ||
      e.type == DioExceptionType.unknown;
}

Map<String, dynamic>? _tryDecodeJsonMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is String && raw.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
  }
  return null;
}

/// Sends a JSON GET/POST request via IPv4-first [dio], automatically falling back
/// to Android's native `HttpURLConnection` stack if the Dart socket layer fails.
Future<ResilientJsonResponse> resilientCloudJsonRequest({
  required Dio dio,
  required String method,
  required String url,
  Map<String, String> headers = const <String, String>{},
  Map<String, Object?>? jsonBody,
  Duration receiveTimeout = const Duration(seconds: 65),
  Duration sendTimeout = const Duration(seconds: 50),
  CancelToken? cancelToken,
}) async {
  try {
    final resp = await dio.request<dynamic>(
      url,
      data: jsonBody,
      cancelToken: cancelToken,
      options: Options(
        method: method.toUpperCase(),
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
        headers: headers.isEmpty
            ? null
            : Map<String, Object>.from(headers),
        validateStatus: (_) => true,
      ),
    );
    final code = resp.statusCode ?? 0;
    final rawText = resp.data is String ? resp.data as String : '';
    final map = _tryDecodeJsonMap(resp.data);
    return ResilientJsonResponse(
      statusCode: code,
      data: map,
      rawBody: rawText,
    );
  } on DioException catch (firstErr) {
    if (CancelToken.isCancel(firstErr)) rethrow;
    if (!_isTransportLevelFailure(firstErr) || !Platform.isAndroid) {
      rethrow;
    }

    // Layer 2: Seamless fallback via Android's native HttpURLConnection stack
    final nativeHeaders = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      ...headers,
    };
    final nativeResp = await NativeAndroidBridge.nativeHttpRequest(
      method: method,
      url: url,
      headers: nativeHeaders,
      body: jsonBody != null ? jsonEncode(jsonBody) : null,
      timeoutMs: receiveTimeout.inMilliseconds,
    );

    if (cancelToken?.isCancelled == true) {
      throw DioException.requestCancelled(
        requestOptions: firstErr.requestOptions,
        reason: 'Cancelled',
      );
    }

    if (nativeResp.hasHttpResponse) {
      return ResilientJsonResponse(
        statusCode: nativeResp.statusCode!,
        data: _tryDecodeJsonMap(nativeResp.body),
        rawBody: nativeResp.body,
      );
    }

    // Both Dart IPv4-first socket and Native Android stack failed — preserve full cause
    final combinedMsg =
        '${firstErr.message ?? firstErr.type.name} (${firstErr.error ?? ""}) | Native: ${nativeResp.error ?? "failed"}';
    throw DioException(
      requestOptions: firstErr.requestOptions,
      type: firstErr.type,
      error: firstErr.error ?? nativeResp.error,
      message: combinedMsg,
    );
  }
}

/// Returns a short, human-readable diagnostic cause for network failures
/// (e.g. SSL/Clock mismatch, DNS failure, Timeout, or Connection Reset).
String extractNetworkCauseHint(Object error, {required bool isArabic}) {
  final raw = error.toString().toLowerCase();
  if (raw.contains('certificate') ||
      raw.contains('handshake') ||
      raw.contains('ssl') ||
      raw.contains('tls') ||
      raw.contains('x509') ||
      raw.contains('not yet valid')) {
    return isArabic ? 'تحقّق من ضبط التاريخ والوقت / SSL' : 'Check device date/time or SSL';
  }
  if (raw.contains('failed host lookup') ||
      raw.contains('unknownhost') ||
      raw.contains('no address associated')) {
    return isArabic ? 'فشل DNS — تحقّق من الإنترنت' : 'DNS lookup failed';
  }
  if (raw.contains('timeout') || raw.contains('timed out')) {
    return isArabic ? 'انتهت مهلة الاتصال بالسيرفر' : 'Connection timed out';
  }
  if (raw.contains('reset') ||
      raw.contains('refused') ||
      raw.contains('abort') ||
      raw.contains('eof')) {
    return isArabic
        ? 'انقطع الاتصال — قد تقيّد الشبكة السيرفر'
        : 'Connection reset — network may restrict server';
  }
  return isArabic ? 'تعذّر الوصول للسيرفر' : 'Server unreachable';
}
