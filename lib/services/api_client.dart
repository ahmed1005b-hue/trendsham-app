import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../config/api_config.dart';
import 'api_exception.dart';
import 'auth_token_storage.dart';

class ApiClient {
  /// لغة الواجهة الحالية؛ تُرسل مع كل طلب ليرد السيرفر برسائله بنفس اللغة.
  /// يضبطها [AppSettingsProvider] عند التحميل وعند تغيير اللغة.
  static String languageCode = 'ar';

  /// يُستدعى عند رد 401 على طلب يحمل توكن الدخول (انتهت الجلسة على السيرفر).
  /// يضبطه [AuthProvider] ليغلق الجلسة محلياً ويفتح شاشة الدخول.
  static void Function(String message)? onUnauthorized;

  /// طلبات لا تستدعي [onUnauthorized] حتى لا تتكرر الحلقة (الخروج نفسه).
  static const Set<String> _unauthorizedHookSkips = {'/auth/logout'};

  /// مهلة الطلب العادي، ومهلة أطول لرفع الصور (المهلة لا تلغي الطلب على السيرفر).
  static const Duration _defaultTimeout = Duration(seconds: 15);
  static const Duration _uploadTimeout = Duration(seconds: 120);

  /// «وضع الدعم»: موظف داخل لوحة متجر بإذن البائع. توكن محدود المدة على حساب البائع،
  /// في الذاكرة فقط: كل الطلبات تحمله بدل توكن الموظف حتى يخرج من لوحة المتجر.
  static String? supportAccessToken;

  /// يُستدعى مرة واحدة عندما يُنهي السيرفر «وضع الدعم» (أنهى البائع الإذن، انتهت المدة،
  /// أو لم يعد الموظف في فريق الدعم). تضبطه شاشة لوحة المتجر لتخرج منها.
  static void Function(String message)? onSupportAccessEnded;

  static const String _supportAccessEnded = 'انتهى دخولك إلى لوحة المتجر.';

  /// يُنهي «وضع الدعم» محلياً: تعود الطلبات إلى توكن الموظف.
  static void endSupportAccess({String? message}) {
    if (supportAccessToken == null) return;
    supportAccessToken = null;
    final callback = onSupportAccessEnded;
    onSupportAccessEnded = null;
    if (message != null) callback?.call(message);
  }

  /// كل توكنات «وضع الدعم» في هذه الجلسة: رد 401 على طلب حمل أحدها لا يُخرج الموظف من حسابه.
  static final Set<String> _supportTokens = {};

  /// يبدأ «وضع الدعم» بتوكن لوحة المتجر.
  static void startSupportAccess(String token,
      {required void Function(String message) onEnded}) {
    supportAccessToken = token;
    _supportTokens.add(token);
    onSupportAccessEnded = onEnded;
  }

  /// رسالة انتهاء «وضع الدعم» إن كان الرد على طلب بتوكن الدعم يُنهيه:
  /// 401 (انتهت المدة أو حُذف التوكن) أو 409 بالرمز support_access_ended. وإلا null.
  @visibleForTesting
  static String? supportAccessEndMessage(http.Response res) {
    final auth = res.request?.headers['Authorization'] ?? '';
    if (!auth.startsWith('Bearer ') ||
        !_supportTokens.contains(auth.substring(7))) {
      return null;
    }
    if (res.statusCode == 401) return _supportAccessEnded;
    if (res.statusCode != 409) return null;
    try {
      final decoded =
          jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
      if (decoded is Map && decoded['code'] == 'support_access_ended') {
        return decoded['message']?.toString() ?? _supportAccessEnded;
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  /// ينهي «وضع الدعم» ويرمي رسالته إن كان الرد يُنهيه.
  static void _checkSupportAccessEnded(http.Response res) {
    final message = supportAccessEndMessage(res);
    if (message == null) return;
    endSupportAccess(message: message);
    throw ApiException(message, statusCode: res.statusCode);
  }

  final AuthTokenStorage _tokenStorage = AuthTokenStorage();

  Future<String?> get token async =>
      supportAccessToken ?? await _tokenStorage.read();

  Future<void> saveToken(String token) => _tokenStorage.write(token);

  Future<void> clearToken() => _tokenStorage.delete();

  Future<Map<String, String>> _headers({
    bool withAuth = true,
    Map<String, String>? extraHeaders,
  }) async {
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-App-Locale': languageCode,
    };

    if (withAuth) {
      final t = await token;
      if (t != null) headers['Authorization'] = 'Bearer $t';
    }

    if (extraHeaders != null) headers.addAll(extraHeaders);
    return headers;
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    if (!ApiConfig.isTransportAllowed(
      ApiConfig.baseUrl,
      allowInsecureHttp: ApiConfig.allowInsecureHttp,
    )) {
      throw const ApiException(
        'نسخة الإنتاج تتطلب عنوان API آمنًا يبدأ بـ HTTPS.',
      );
    }

    Map<String, String>? cleanQuery;
    if (query != null) {
      cleanQuery = {};
      query.forEach((k, v) {
        if (v != null) cleanQuery![k] = v.toString();
      });
    }
    return Uri.parse('${ApiConfig.baseUrl}$path')
        .replace(queryParameters: cleanQuery);
  }

  Future<http.Response> _send(Future<http.Response> Function() requestFn,
      {Duration timeout = _defaultTimeout}) async {
    try {
      return await requestFn().timeout(timeout);
    } on SocketException catch (_) {
      throw const ApiException(
        'يتعذر الاتصال بالسيرفر. يرجى التأكد من تشغيل السيرفر والاتصال بالشبكة.',
      );
    } on http.ClientException catch (_) {
      throw const ApiException(
        'فشل الاتصال بالسيرفر. يرجى التأكد من صحة الرابط والشبكة.',
      );
    } on TimeoutException catch (_) {
      throw const ApiException(
        'انتهت مهلة الاتصال بالسيرفر (Timeout). يرجى المحاولة لاحقاً.',
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('تعذّر الاتصال بالسيرفر: $e');
    }
  }

  Future<dynamic> get(String path,
      {Map<String, dynamic>? query,
      bool withAuth = true,
      Map<String, String>? headers,
      Duration? timeout}) async {
    final res = await _send(() async {
      return http.get(_uri(path, query),
          headers: await _headers(withAuth: withAuth, extraHeaders: headers));
    }, timeout: timeout ?? _defaultTimeout);
    return _handle(res, withAuth: withAuth, path: path);
  }

  Future<dynamic> post(String path,
      {Map<String, dynamic>? body,
      bool withAuth = true,
      Map<String, String>? headers}) async {
    final res = await _send(() async {
      return http.post(
        _uri(path),
        headers: await _headers(withAuth: withAuth, extraHeaders: headers),
        body: jsonEncode(body ?? {}),
      );
    });
    return _handle(res, withAuth: withAuth, path: path);
  }

  Future<dynamic> put(String path, {Map<String, dynamic>? body}) async {
    final res = await _send(() async {
      return http.put(
        _uri(path),
        headers: await _headers(),
        body: jsonEncode(body ?? {}),
      );
    });
    return _handle(res, path: path);
  }

  Future<dynamic> delete(String path, {Map<String, dynamic>? body}) async {
    final res = await _send(() async {
      return http.delete(
        _uri(path),
        headers: await _headers(),
        body: body == null ? null : jsonEncode(body),
      );
    });
    return _handle(res, path: path);
  }

  /// لإرسال فورم فيه صور (multipart) - يستخدم لإنشاء/تعديل منتج.
  Future<dynamic> postMultipart(
    String path, {
    required Map<String, String> fields,
    List<XFile>? images,
    Map<String, XFile>? files,
    String method = 'POST',
    String imageParamName = 'images[]',
  }) async {
    final res = await _send(() async {
      final request = http.MultipartRequest('POST', _uri(path));

      final t = await token;
      if (t != null) request.headers['Authorization'] = 'Bearer $t';
      request.headers['Accept'] = 'application/json';
      request.headers['X-App-Locale'] = languageCode;

      request.fields.addAll(fields);
      if (method == 'PUT') {
        request.fields['_method'] = 'PUT';
      }

      if (images != null && images.isNotEmpty) {
        for (final image in images) {
          request.files.add(
              await http.MultipartFile.fromPath(imageParamName, image.path));
        }
      }
      if (files != null) {
        for (final entry in files.entries) {
          request.files.add(
            await http.MultipartFile.fromPath(entry.key, entry.value.path),
          );
        }
      }

      final streamed = await request.send();
      return http.Response.fromStream(streamed);
    }, timeout: _uploadTimeout);
    return _handle(res, path: path);
  }

  Future<dynamic> postMultipartNoAuth(
    String path, {
    required Map<String, String> fields,
    required Map<String, XFile> files,
  }) async {
    final res = await _send(() async {
      final request = http.MultipartRequest('POST', _uri(path));
      request.headers['Accept'] = 'application/json';
      request.headers['X-App-Locale'] = languageCode;
      request.fields.addAll(fields);
      for (final entry in files.entries) {
        request.files.add(
          await http.MultipartFile.fromPath(entry.key, entry.value.path),
        );
      }
      final streamed = await request.send();
      return http.Response.fromStream(streamed);
    }, timeout: _uploadTimeout);
    return _handle(res, withAuth: false, path: path);
  }

  Future<Uint8List> getBytes(String path, {Map<String, String>? query}) async {
    final res = await _send(() async {
      return http.get(_uri(path, query), headers: await _headers());
    });

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return res.bodyBytes;
    }

    final bodyText = _normalizeBodyText(res.bodyBytes);
    dynamic decoded;
    try {
      decoded = bodyText.isNotEmpty ? jsonDecode(bodyText) : null;
    } catch (_) {
      decoded = null;
    }
    _checkSupportAccessEnded(res);
    if (res.statusCode == 401) {
      _notifyUnauthorized(path);
      throw const ApiException(_sessionExpired, statusCode: 401);
    }
    final message = decoded is Map && decoded['message'] != null
        ? decoded['message'].toString()
        : 'تعذّر تحميل الوثيقة.';
    throw ApiException(message, statusCode: res.statusCode);
  }

  String _normalizeBodyText(List<int> bytes) {
    var text = utf8.decode(bytes, allowMalformed: true);
    if (text.startsWith('\uFEFF')) {
      text = text.substring(1);
    }
    return text;
  }

  dynamic _decodeJsonBody(http.Response res) {
    final bodyText = _normalizeBodyText(res.bodyBytes);
    if (bodyText.isEmpty) return null;
    try {
      return jsonDecode(bodyText);
    } on FormatException {
      final trimmed = bodyText.trimLeft();
      final objectStart = trimmed.indexOf('{');
      final arrayStart = trimmed.indexOf('[');
      var start = -1;
      if (objectStart >= 0 && arrayStart >= 0) {
        start = objectStart < arrayStart ? objectStart : arrayStart;
      } else if (objectStart >= 0) {
        start = objectStart;
      } else if (arrayStart >= 0) {
        start = arrayStart;
      }
      if (start > 0) {
        return jsonDecode(trimmed.substring(start));
      }
      rethrow;
    }
  }

  dynamic _handle(http.Response res, {bool withAuth = true, String? path}) {
    if (withAuth) _checkSupportAccessEnded(res);
    if (res.statusCode == 401 && withAuth) {
      _notifyUnauthorized(path);
    }
    return handleResponse(res, withAuth: withAuth);
  }

  static const String _sessionExpired =
      'انتهت صلاحية الجلسة، سجّل دخولك من جديد.';

  /// يُستدعى لكل رد 401 على طلب يحمل التوكن.
  @visibleForTesting
  static void notifyUnauthorized(String? path) => _notifyUnauthorized(path);

  static void _notifyUnauthorized(String? path) {
    if (path != null && _unauthorizedHookSkips.contains(path)) return;
    onUnauthorized?.call(_sessionExpired);
  }

  /// يحوّل الرد إلى بيانات أو [ApiException]. رد خطأ ليس JSON (صفحة 502/503 مثلاً)
  /// يصبح رسالة عامة بدل FormatException.
  @visibleForTesting
  dynamic handleResponse(http.Response res, {bool withAuth = true}) {
    final ok = res.statusCode >= 200 && res.statusCode < 300;
    dynamic decoded;
    try {
      decoded = _decodeJsonBody(res);
    } on FormatException {
      if (ok) rethrow;
      decoded = null;
    }

    if (ok) {
      return decoded;
    }

    if (res.statusCode == 401 && withAuth) {
      throw const ApiException(_sessionExpired, statusCode: 401);
    }

    if (res.statusCode == 422 && decoded is Map && decoded['errors'] is Map) {
      final errors = Map<String, dynamic>.from(decoded['errors'] as Map);
      final firstError = _firstErrorMessage(errors) ??
          decoded['message']?.toString() ??
          'حدث خطأ، حاول مرة أخرى.';
      throw ApiException(firstError, statusCode: 422, errors: errors);
    }

    final message = (decoded is Map && decoded['message'] != null)
        ? decoded['message'].toString()
        : (res.statusCode >= 500
            ? 'الخادم غير متاح حالياً، حاول بعد قليل.'
            : 'حدث خطأ، حاول مرة أخرى.');

    throw ApiException(message,
        statusCode: res.statusCode,
        code: decoded is Map ? decoded['code']?.toString() : null);
  }

  /// أول رسالة في أخطاء التحقق، أياً كان شكلها (قائمة أو نص).
  static String? _firstErrorMessage(Map<String, dynamic> errors) {
    for (final value in errors.values) {
      if (value is List && value.isNotEmpty) return value.first.toString();
      if (value is String && value.isNotEmpty) return value;
    }
    return null;
  }
}
