/// Resilient Multi-Layer HTTP Transport for All Android Models (32-bit & 64-bit):
///
/// Layer 1: Dart `Dio` configured with an IPv4-first `connectionFactory` (avoids broken
///          IPv6 AAAA hangs on older 32-bit Android phones and routers while keeping full
///          strict TLS SNI + Dart's bundled modern Mozilla root store for Android 7.0+).
/// Layer 1.5: Automatic DNS-over-HTTPS (Cloudflare 1.1.1.1 / Google 8.8.8.8) clean IPv4
///            lookup fallback when local ISP DNS fails or poisons `*.workers.dev`.
/// Layer 2: Automatic seamless fallback to Android's native `HttpURLConnection` bridge
///          (backed by bundled ISRG Root X1/X2 & GTS Root R1/R4 CAs in network_security_config)
///          when Dart's socket layer encounters carrier APN proxies, VPNs, or Private DNS.
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../constants/app_constants.dart';
import '../media/native_bridge.dart';

const String _appUserAgent = 'PromptGemini/$appVersion (Android)';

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
  Duration perIpTimeout,
) async {
  Object? lastErr;
  final limit = addrs.length > 3 ? 3 : addrs.length;
  for (var i = 0; i < limit; i++) {
    try {
      return await Socket.connect(addrs[i], port, timeout: perIpTimeout);
    } catch (e) {
      lastErr = e;
    }
  }
  throw lastErr ?? SocketException('Unable to connect to port $port');
}

/// Resolves clean IPv4 A-records via DNS-over-HTTPS (Cloudflare 1.1.1.1 -> Google 8.8.8.8)
/// to recover automatically from ISP DNS failures or DNS poisoning on `*.workers.dev`.
Future<List<InternetAddress>> _lookupIpv4ViaDoh(String host) async {
  if (host.isEmpty ||
      host == '1.1.1.1' ||
      host == '8.8.8.8' ||
      host == 'dns.google' ||
      InternetAddress.tryParse(host) != null) {
    return const <InternetAddress>[];
  }

  final endpoints = <Uri>[
    Uri.https('1.1.1.1', '/dns-query', <String, String>{
      'name': host,
      'type': 'A',
    }),
    Uri.https('8.8.8.8', '/resolve', <String, String>{
      'name': host,
      'type': 'A',
    }),
  ];

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    for (final ep in endpoints) {
      try {
        final req = await client.getUrl(ep).timeout(const Duration(seconds: 5));
        req.headers.set('Accept', 'application/dns-json');
        req.headers.set('User-Agent', _appUserAgent);
        final resp = await req.close().timeout(const Duration(seconds: 5));
        if (resp.statusCode != 200) {
          await resp.drain<void>();
          continue;
        }
        final text = await utf8.decodeStream(resp);
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) {
          final answers = decoded['Answer'];
          if (answers is List<dynamic>) {
            final addrs = <InternetAddress>[];
            for (final item in answers) {
              if (item is Map<String, dynamic> && item['type'] == 1) {
                final ip = item['data']?.toString().trim() ?? '';
                final parsed = InternetAddress.tryParse(ip);
                if (parsed != null &&
                    parsed.type == InternetAddressType.IPv4) {
                  addrs.add(parsed);
                }
              }
            }
            if (addrs.isNotEmpty) return addrs;
          }
        }
      } catch (_) {}
    }
  } finally {
    client.close(force: true);
  }
  return const <InternetAddress>[];
}

Future<Socket> _connectHostResilient(Uri uri) async {
  final port = uri.port == 0 ? (uri.scheme == 'https' ? 443 : 80) : uri.port;
  List<InternetAddress> ipv4Addrs = const <InternetAddress>[];
  try {
    ipv4Addrs = await InternetAddress.lookup(
      uri.host,
      type: InternetAddressType.IPv4,
    ).timeout(const Duration(seconds: 6));
  } catch (_) {}

  Socket? raw;
  Object? primaryErr;

  if (ipv4Addrs.isNotEmpty) {
    try {
      raw = await _connectFirstIpv4(
        ipv4Addrs,
        port,
        const Duration(seconds: 7),
      );
    } catch (e) {
      primaryErr = e;
    }
  }

  // Layer 1.5: If system DNS returned nothing OR connecting to system IPv4 failed,
  // try clean DNS-over-HTTPS IPv4 lookup (handles ISP DNS poisoning cleanly).
  if (raw == null) {
    final dohAddrs = await _lookupIpv4ViaDoh(uri.host);
    final fresh = dohAddrs
        .where((a) => !ipv4Addrs.any((old) => old.address == a.address))
        .toList();
    if (fresh.isNotEmpty) {
      try {
        raw = await _connectFirstIpv4(
          fresh,
          port,
          const Duration(seconds: 7),
        );
      } catch (e) {
        primaryErr ??= e;
      }
    }
  }

  if (raw != null) {
    if (uri.scheme == 'https') {
      try {
        return await SecureSocket.secure(raw, host: uri.host);
      } catch (_) {
        raw.destroy();
        rethrow;
      }
    }
    return raw;
  }

  // Final OS dual-stack fallback (handles IPv6-only NAT64 mobile carriers)
  try {
    if (uri.scheme == 'https') {
      return await SecureSocket.connect(
        uri.host,
        port,
        timeout: const Duration(seconds: 10),
      );
    }
    return await Socket.connect(
      uri.host,
      port,
      timeout: const Duration(seconds: 10),
    );
  } catch (e) {
    throw primaryErr ?? e;
  }
}

/// IPv4-first + DoH-resilient `HttpClient.connectionFactory` with strict TLS SNI.
Future<ConnectionTask<Socket>> ipv4FirstConnectionFactory(
  Uri uri,
  String? proxyHost,
  int? proxyPort,
) async {
  if (proxyHost != null && proxyPort != null) {
    return Socket.startConnect(proxyHost, proxyPort);
  }

  var cancelled = false;
  final future = _connectHostResilient(uri).then((sock) {
    if (cancelled) {
      sock.destroy();
      throw const SocketException('Connection cancelled');
    }
    return sock;
  });

  return ConnectionTask.fromSocket<Socket>(future, () {
    cancelled = true;
    future.then<void>((s) => s.destroy(), onError: (Object _) {});
  });
}

/// Builds a [Dio] instance hardened for 32-bit and older Android devices.
Dio createResilientDio({
  String baseUrl = '',
  Duration connectTimeout = const Duration(seconds: 24),
  Duration receiveTimeout = const Duration(seconds: 65),
  Duration sendTimeout = const Duration(seconds: 50),
  Map<String, Object>? headers,
}) {
  final mergedHeaders = <String, Object>{
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'User-Agent': _appUserAgent,
    if (headers != null) ...headers,
  };

  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      sendTimeout: sendTimeout,
      headers: mergedHeaders,
    ),
  );

  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () {
      final client = HttpClient()
        ..connectionTimeout = connectTimeout
        ..idleTimeout = const Duration(seconds: 15)
        ..userAgent = _appUserAgent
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

/// Sends a JSON GET/POST request via IPv4-first + DoH [dio], automatically falling back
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
  final reqHeaders = <String, String>{
    'User-Agent': _appUserAgent,
    ...headers,
  };

  try {
    final resp = await dio.request<dynamic>(
      url,
      data: jsonBody,
      cancelToken: cancelToken,
      options: Options(
        method: method.toUpperCase(),
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
        headers: Map<String, Object>.from(reqHeaders),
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
      ...reqHeaders,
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

    // Both Dart IPv4/DoH socket and Native Android stack failed — preserve full cause
    final combinedMsg =
        '${firstErr.message ?? firstErr.type.name} (${firstErr.error ?? ""}) | Native: ${nativeResp.error ?? "failed"}';
    throw DioException(
      requestOptions: firstErr.requestOptions,
      type: DioExceptionType.connectionError,
      error: firstErr.error ?? nativeResp.error,
      message: combinedMsg,
    );
  }
}

/// Returns a short, human-readable diagnostic cause for network failures
/// (e.g. SSL/Clock mismatch, DNS failure, Timeout, Carrier block, or Connection Reset).
String extractNetworkCauseHint(Object error, {required bool isArabic}) {
  final raw = error.toString().toLowerCase();
  if (raw.contains('certificate') ||
      raw.contains('handshake') ||
      raw.contains('ssl') ||
      raw.contains('tls') ||
      raw.contains('x509') ||
      raw.contains('trust anchor') ||
      raw.contains('certpath') ||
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
  if (raw.contains('http 403') || raw.contains('captive') || raw.contains('non-json')) {
    return isArabic
        ? 'الشبكة تحظر الاتصال بالسيرفر (جرّب Wi-Fi أو DNS 1.1.1.1)'
        : 'Network/ISP blocked server (try Wi-Fi or 1.1.1.1 DNS)';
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
