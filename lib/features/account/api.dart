import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

typedef Json = Map<String, dynamic>;

class ApiFailure implements Exception {
  const ApiFailure(this.status, this.message);
  final int status;
  final String message;
}

Uri apiOrigin() {
  const configured = String.fromEnvironment('SIDEWAVE_API');
  final uri = Uri.parse(
    configured.isNotEmpty
        ? configured
        : kIsWeb
        ? Uri.base.origin
        : 'http://127.0.0.1:8080',
  );
  if (uri.userInfo.isNotEmpty ||
      uri.host.isEmpty ||
      !(uri.scheme == 'https' ||
          (uri.scheme == 'http' &&
              ['127.0.0.1', 'localhost', '::1'].contains(uri.host)))) {
    throw StateError(
      'Sidewave requires HTTPS or a loopback development server.',
    );
  }
  if (kIsWeb && uri.origin != Uri.base.origin) {
    throw StateError('Serve Flutter web and the API on the same origin.');
  }
  return uri;
}

/// Web uses the same-origin HttpOnly cookie. Native clients keep it in
/// platform secure storage, scoped to this installation and API origin.
class AccountApi {
  AccountApi({http.Client? client, Uri? origin, bool? secure})
    : _client = client ?? http.Client(),
      _origin = origin ?? apiOrigin(),
      _secure = secure ?? !kIsWeb;
  final http.Client _client;
  final Uri _origin;
  final bool _secure;
  static const _storage = FlutterSecureStorage();
  String get _key => 'sidewave.session.${_origin.origin}';

  Uri endpoint(String route) => _origin.resolve('/_api/$route');

  Future<Map<String, String>> mediaHeaders(int owner) async {
    if (!_secure) return const {};
    final cookie = await _storage.read(key: _key);
    if (cookie == null) {
      throw const ApiFailure(401, 'Sign in again to continue.');
    }
    return {'cookie': cookie, 'X-Sidewave-Account': '$owner'};
  }

  Future<Json> call(
    String route, {
    Json? data,
    int? owner,
    Uint8List? recording,
  }) async {
    final auth = route.startsWith('auth/');
    final request =
        http.Request(
            data == null && recording == null ? 'GET' : 'POST',
            endpoint(route),
          )
          ..followRedirects = false
          ..headers['accept'] = 'application/json';
    if (owner != null) request.headers['X-Sidewave-Account'] = '$owner';
    if (recording != null) {
      request.headers['content-type'] = 'application/octet-stream';
      request.bodyBytes = recording;
    } else if (data != null) {
      request.headers['content-type'] = 'application/json';
      request.bodyBytes = utf8.encode(jsonEncode(auth ? {'json': data} : data));
    }
    if (_secure) {
      final cookie = await _storage.read(key: _key);
      if (cookie != null) request.headers['cookie'] = cookie;
    }
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(
          Duration(
            seconds:
                route.startsWith('account/clips') || route == 'account/privacy'
                ? 100
                : 12,
          ),
        );
    final status = response.statusCode;
    if (_secure) {
      final cookie = response.headers['set-cookie']?.split(';').first;
      if (status == 401 ||
          status == 200 &&
              (route == 'auth/logout' ||
                  (route == 'account/privacy' && data?['action'] == 'delete') ||
                  (route == 'account/recovery' &&
                      data?['action'] == 'reset'))) {
        await _storage.delete(key: _key);
      } else if (status >= 200 && status < 300 && cookie != null) {
        await _storage.write(key: _key, value: cookie);
      }
    }
    if (status < 200 || status >= 300) {
      if (const {
        'account/privacy',
        'account/recovery',
        'account/shared',
        'account/membership',
        'account/devices',
        'account/rooms',
        'account/social',
        'account/clips',
        'account/clips/upload',
      }.contains(route.split('?').first)) {
        try {
          final body = jsonDecode(utf8.decode(response.bodyBytes));
          if (body is Json && body['error'] is String) {
            throw ApiFailure(status, body['error'] as String);
          }
        } on FormatException {
          // Fall through for proxy errors without JSON.
        }
      }
      throw ApiFailure(status, switch (status) {
        401 || 403 => 'Sign in again to continue.',
        409 => 'Your account changed on another device.',
        413 => 'The data is too large to save.',
        429 => 'Please wait before trying again.',
        _ => 'Unable to save these changes. Please try again.',
      });
    }
    if (route == 'account/privacy' && data?['action'] == 'media') {
      final mime = response.headers['content-type']?.split(';').first;
      if (mime != 'audio/mpeg' && mime != 'video/mp4') {
        throw const ApiFailure(502, 'Unexpected file format.');
      }
      return {'mime': mime, 'bytes': response.bodyBytes};
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    return auth ? decoded['json'] as Json : decoded;
  }

  void close() => _client.close();
}
