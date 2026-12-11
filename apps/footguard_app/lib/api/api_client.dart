import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Error with a message that is safe to show to a patient.
class ApiException implements Exception {
  ApiException(this.message, {this.status, this.offline = false});

  final String message;
  final int? status;
  final bool offline;

  @override
  String toString() => message;
}

typedef Json = Map<String, dynamic>;

/// Thin HTTP client for the FootGuard backend. Base URL and token are read lazily so
/// Settings changes apply immediately.
class ApiClient {
  ApiClient(this._base, this._token, {this.onUnauthorized, http.Client? client}) : _http = client ?? http.Client();

  final String Function() _base;
  final String? Function() _token;
  final void Function()? onUnauthorized;
  final http.Client _http;

  static const _timeout = Duration(seconds: 25);

  Uri _uri(String path, [Map<String, String>? q]) {
    final base = Uri.parse(_base());
    return base.replace(path: '${base.path}$path', queryParameters: q == null || q.isEmpty ? null : q);
  }

  Map<String, String> get _headers {
    final h = {'Content-Type': 'application/json', 'Accept': 'application/json'};
    final t = _token();
    if (t != null && t.isNotEmpty) h['Authorization'] = 'Bearer $t';
    return h;
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _send(() => _http.get(_uri(path, query), headers: _headers));

  Future<dynamic> post(String path, [Object? body, Duration? timeout]) =>
      _send(() => _http.post(_uri(path), headers: _headers, body: jsonEncode(body ?? {})), timeout);

  Future<dynamic> patch(String path, Object body) =>
      _send(() => _http.patch(_uri(path), headers: _headers, body: jsonEncode(body)));

  Future<dynamic> put(String path, Object body) =>
      _send(() => _http.put(_uri(path), headers: _headers, body: jsonEncode(body)));

  /// GET that returns the raw body bytes (CSV downloads).
  Future<List<int>> getBytes(String path, {Map<String, String>? query}) async {
    final h = Map.of(_headers)..remove('Content-Type');
    h['Accept'] = '*/*';
    http.Response r;
    try {
      r = await _http.get(_uri(path, query), headers: h).timeout(_timeout);
    } on TimeoutException {
      throw ApiException('The server took too long to answer.', offline: true);
    } catch (_) {
      throw ApiException('Cannot reach the server.', offline: true);
    }
    if (r.statusCode >= 200 && r.statusCode < 300) return r.bodyBytes;
    throw ApiException('Download failed (${r.statusCode}).', status: r.statusCode);
  }

  /// Multipart upload of one file from bytes (works on web, where file paths do not exist).
  Future<dynamic> upload(String path, List<int> bytes, String filename, {String field = 'file'}) {
    return _send(() async {
      final req = http.MultipartRequest('POST', _uri(path));
      final t = _token();
      if (t != null && t.isNotEmpty) req.headers['Authorization'] = 'Bearer $t';
      req.headers['Accept'] = 'application/json';
      req.files.add(http.MultipartFile.fromBytes(field, bytes, filename: filename));
      return http.Response.fromStream(await _http.send(req));
    }, const Duration(seconds: 120));
  }

  Future<Json> getMap(String path, {Map<String, String>? query}) async =>
      ((await get(path, query: query)) as Map).cast<String, dynamic>();

  Future<List<Json>> getList(String path, {Map<String, String>? query}) async {
    final r = await get(path, query: query);
    if (r is! List) return [];
    return r.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<dynamic> _send(Future<http.Response> Function() call, [Duration? timeout]) async {
    http.Response r;
    try {
      r = await call().timeout(timeout ?? _timeout);
    } on TimeoutException {
      throw ApiException('The server took too long to answer.', offline: true);
    } catch (_) {
      throw ApiException('Cannot reach the server.', offline: true);
    }
    final text = utf8.decode(r.bodyBytes);
    dynamic body;
    try {
      body = text.isEmpty ? null : jsonDecode(text);
    } catch (_) {
      body = text;
    }
    if (r.statusCode >= 200 && r.statusCode < 300) return body;
    if (r.statusCode == 401 && _token() != null && onUnauthorized != null) {
      // Expired / invalid session: drop it, except on the login call itself.
      if (!r.request!.url.path.endsWith('/auth/login')) onUnauthorized!();
    }
    throw ApiException(_detail(body) ?? 'Request failed (${r.statusCode}).', status: r.statusCode);
  }

  static String? _detail(dynamic body) {
    if (body is Map && body['detail'] != null) {
      final d = body['detail'];
      if (d is String) return d;
      if (d is List && d.isNotEmpty && d.first is Map) return (d.first as Map)['msg']?.toString();
      return d.toString();
    }
    return null;
  }
}
