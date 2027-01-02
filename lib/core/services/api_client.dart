import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import '../config/api_config.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'storage_service.dart';

import 'connectivity_service.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    ref.watch(storageServiceProvider),
    onNetworkFailure: () => ref.read(connectivityProvider.notifier).reportNetworkFailure(),
  );
});

class ApiClient {
  final StorageService _storage;
  final void Function()? _onNetworkFailure;

  ApiClient(this._storage, {void Function()? onNetworkFailure})
      : _onNetworkFailure = onNetworkFailure;

  static const Duration _timeout = Duration(seconds: 30);

  /// One client for the app's lifetime keeps HTTPS connections alive, so
  /// requests after the first skip the TCP + TLS handshake (often 100–400 ms
  /// on mobile networks). Top-level `http.get` etc. open a new one each call.
  static final http.Client _http = http.Client();

  /// The refresh currently in flight, shared by every request that needs it.
  /// Supabase rotates refresh tokens, so two parallel refreshes can invalidate
  /// each other and sign the user out.
  static Future<Session?>? _pendingRefresh;

  static Future<Session?> _refreshSessionOnce() {
    return _pendingRefresh ??= Supabase.instance.client.auth
        .refreshSession()
        .then<Session?>((res) => res.session)
        .catchError((Object e) {
          debugPrint('Failed to refresh session: $e');
          return Supabase.instance.client.auth.currentSession;
        })
        .whenComplete(() => _pendingRefresh = null);
  }

  Future<Map<String, String>> _headers({bool requireAuth = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (requireAuth) {
      var session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        final expiresAt = session.expiresAt;
        // If expired or expiring within 60 seconds, refresh synchronously
        if (expiresAt != null && (DateTime.now().millisecondsSinceEpoch ~/ 1000) > (expiresAt - 60)) {
          session = await _refreshSessionOnce();
        }
        if (session != null) {
          headers['Authorization'] = 'Bearer ${session.accessToken}';
        }
      }
    }
    return headers;
  }

  Future<Uint8List> downloadApiPdf(String path) async {
    final base = Uri.parse(ApiConfig.baseUrl);
    final uri = base.resolve(path);
    if (uri.origin != base.origin) {
      throw const FormatException('Invalid PDF download URL');
    }
    final response = await _guard(() async {
      final request = http.Request('GET', uri)..followRedirects = false;
      request.headers.addAll(await _headers());
      request.headers['Accept'] = 'application/pdf';
      final client = http.Client();
      try {
        return await http.Response.fromStream(await client.send(request));
      } finally {
        client.close();
      }
    });
    if (response.statusCode != 200 ||
        !(response.headers['content-type']?.startsWith('application/pdf') ??
            false) ||
        response.bodyBytes.isEmpty) {
      throw const FormatException('The server could not provide the PDF');
    }
    return response.bodyBytes;
  }

  Future<dynamic> get(
    String url, {
    bool requireAuth = true,
    Map<String, String>? query,
  }) async {
    Uri uri = Uri.parse(url);
    if (query != null) uri = uri.replace(queryParameters: query);
    final res = await _guard(
      () async =>
          _http.get(uri, headers: await _headers(requireAuth: requireAuth)),
    );
    return _handle(res);
  }

  Future<dynamic> post(
    String url, {
    dynamic body,
    bool requireAuth = true,
    Duration? timeout,
  }) async {
    final res = await _guard(() async => _http.post(
          Uri.parse(url),
          headers: await _headers(requireAuth: requireAuth),
          body: body != null ? jsonEncode(body) : null,
      ),
      timeout: timeout,
    );
    return _handle(res);
  }

  Future<dynamic> put(
    String url, {
    dynamic data,
    bool requireAuth = true,
  }) async {
    final res = await _guard(() async => _http.put(
          Uri.parse(url),
          headers: await _headers(requireAuth: requireAuth),
          body: data != null ? jsonEncode(data) : null,
      ),
    );
    return _handle(res);
  }

  Future<dynamic> patch(
    String url, {
    dynamic body,
    dynamic data,
    bool requireAuth = true,
  }) async {
    final payload = body ?? data;
    final res = await _guard(() async => _http.patch(
          Uri.parse(url),
          headers: await _headers(requireAuth: requireAuth),
          body: payload != null ? jsonEncode(payload) : null,
      ),
    );
    return _handle(res);
  }

  Future<dynamic> delete(String url, {bool requireAuth = true}) async {
    final res = await _guard(() async => _http.delete(
          Uri.parse(url),
          headers: await _headers(requireAuth: requireAuth),
      ),
    );
    return _handle(res);
  }

  Future<dynamic> multipartPost(
    String url, {
    required Map<String, String> fields,
    List<MapEntry<String, String>> repeatedFields = const [],
    List<File> files = const [],
    List<int>? fileBytes,
    String? filename,
    String fileField = 'images',
    Map<String, String>? extraHeaders,
    bool requireAuth = true,
    Duration? timeout,
  }) async {
    final res = await _guard(() async {
      final request = http.MultipartRequest('POST', Uri.parse(url));
      final hdrs = await _headers(requireAuth: requireAuth);
      request.headers.addAll(hdrs);
      if (extraHeaders != null && extraHeaders.isNotEmpty) {
        request.headers.addAll(extraHeaders);
      }
      request.fields.addAll(fields);
      if (repeatedFields.isNotEmpty) {
        // http.MultipartRequest.fields is a Map, so repeated keys (like FastAPI
        // List[str] Form fields) must be added as separate MultipartFile string parts.
        for (final entry in repeatedFields) {
          request.files.add(http.MultipartFile.fromString(entry.key, entry.value));
        }
      }
      // All files are sent under the same repeated field name, which FastAPI
      // collects into a `List[UploadFile]`.
      for (final file in files) {
        request.files.add(await http.MultipartFile.fromPath(
          fileField,
          file.path,
          // MultipartFile defaults to application/octet-stream, which the API
          // rejects — label it with the real image MIME type from its extension.
          contentType: _imageMediaType(file.path),
          ),
        );
      }
      if (fileBytes != null && filename != null) {
        request.files.add(http.MultipartFile.fromBytes(
          fileField,
          fileBytes,
          filename: filename,
          contentType: _imageMediaType(filename),
        ));
      }
      final streamed = await _http.send(request);
      return http.Response.fromStream(streamed);
    }, timeout: timeout);
    return _handle(res);
  }

  /// Runs a request, applying a timeout and converting connectivity failures
  /// into a friendly [ApiException] so callers never see raw socket errors.
  Future<http.Response> _guard(
    Future<http.Response> Function() run, {
    Duration? timeout,
  }) async {
    try {
      return await run().timeout(timeout ?? _timeout);
    } on SocketException {
      _onNetworkFailure?.call();
      throw const ApiException(
        message: 'Couldn’t connect. Please check your connection and try again.',
        statusCode: 0,
      );
    } on TimeoutException {
      _onNetworkFailure?.call();
      throw const ApiException(
        message: 'The request timed out. Please try again.',
        statusCode: 0,
      );
    } on http.ClientException {
      _onNetworkFailure?.call();
      throw const ApiException(
        message: 'Couldn’t connect. Please try again.',
        statusCode: 0,
      );
    } on HandshakeException {
      throw const ApiException(
        message: 'A secure connection could not be established. Please try again.',
        statusCode: 0,
      );
    }
  }

  MediaType _imageMediaType(String path) {
    final ext = path.toLowerCase().split('.').last;
    switch (ext) {
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      case 'jpg':
      case 'jpeg':
      default:
        return MediaType('image', 'jpeg');
    }
  }

  dynamic _handle(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return null;
      return jsonDecode(res.body);
    }
    String? code;
    bool? retryable;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is Map<String, dynamic>) {
          code = detail['code'] as String?;
          retryable = detail['retryable'] as bool?;
        }
        code ??= decoded['code'] as String?;
        retryable ??= decoded['retryable'] as bool?;
      }
    } catch (_) {}
    throw ApiException(
      message: _extractMessage(res.body, res.statusCode),
      statusCode: res.statusCode,
      code: code,
      retryable: retryable,
    );
  }

  /// Pulls a human-readable message out of an error body. Handles FastAPI's
  /// `{"detail": "..."}`, its `{"detail": {"message": ...}}`, its
  /// `{"detail": [{"msg": ...}]}` validation shape, and legacy `{"message": ...}`.
  String _extractMessage(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'] ?? decoded['message'] ?? decoded['error'];
        if (detail is String && detail.trim().isNotEmpty) return detail.trim();
        if (detail is Map && detail['message'] is String) {
          return (detail['message'] as String).trim();
        }
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map && first['msg'] is String) {
            return (first['msg'] as String).trim();
          }
        }
      }
    } catch (_) {
      // body wasn't JSON — fall through to the default
    }
    return _defaultMessage(statusCode);
  }

  String _defaultMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Something about that request wasn\'t right. Please check and try again.';
      case 401:
        return 'Your session has expired. Please log in again.';
      case 403:
        return 'You don\'t have permission to do that.';
      case 404:
        return 'We couldn\'t find what you were looking for.';
      case 409:
        return 'That conflicts with something that already exists.';
      case 413:
        return 'That file is too large. Please choose a smaller one.';
      case 415:
        return 'That file type isn\'t supported.';
      case 429:
        return 'You\'re doing that a bit too quickly. Please wait a moment and try again.';
      case 500:
      case 502:
      case 503:
        return 'Our servers are having a moment. Please try again shortly.';
      default:
        return 'Something went wrong (error $statusCode). Please try again.';
    }
  }
}

class ApiException implements Exception {
  final String message;
  final int statusCode;
  final String? code;
  final bool? retryable;
  const ApiException({
    required this.message,
    required this.statusCode,
    this.code,
    this.retryable,
  });

  /// True when the failure was connectivity/timeout rather than a server reply.
  bool get isNetworkError => statusCode == 0;

  @override
  String toString() => message;
}
