import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:html/parser.dart' as html_parser;

import '../models/models.dart';
import 'errors.dart';
import 'rsa.dart';

const _ua =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36';

class JwxtResponse {
  JwxtResponse({
    required this.statusCode,
    required this.uri,
    required this.headers,
    required this.bytes,
  });

  final int statusCode;
  final Uri uri;
  final HttpHeaders headers;
  final Uint8List bytes;

  String? get contentType => headers.contentType?.mimeType;

  String get text => utf8.decode(bytes, allowMalformed: true);

  String get contentDisposition {
    final values = headers['content-disposition'];
    return values == null || values.isEmpty ? '' : values.join(';');
  }
}

class JwxtClient {
  JwxtClient({this.baseUrl = 'https://jwxt.yitsd.edu.cn'})
    : _http = HttpClient()..connectionTimeout = const Duration(seconds: 15);

  final String baseUrl;
  final HttpClient _http;
  final Map<String, String> _cookies = {};
  static const _timeout = Duration(seconds: 25);

  /// Cookie 发生变化时回调（用于把轮换后的会话写回本地存储）。
  void Function(Map<String, String> cookies)? onCookiesChanged;

  Uri absolute(String pathOrUrl) {
    final value = pathOrUrl.trim();
    if (RegExp(
      r'^[a-zA-Z][a-zA-Z0-9+.-]*:',
      caseSensitive: false,
    ).hasMatch(value)) {
      return Uri.parse(value);
    }
    final base = baseUrl.replaceAll(RegExp(r'/+$'), '');
    if (value.startsWith('//')) {
      final scheme = Uri.tryParse(base)?.scheme ?? 'https';
      return Uri.parse('$scheme:$value');
    }
    return Uri.parse(
      base + (value.startsWith('/') ? value : '/$value'),
    );
  }

  static int _effectivePort(Uri uri) {
    if (uri.hasPort) return uri.port;
    return uri.scheme.toLowerCase() == 'https' ? 443 : 80;
  }

  bool _isSameOrigin(Uri a, Uri b) => _isSameOriginUri(a, b);

  bool _allowsCookies(Uri uri) {
    final base = Uri.tryParse(baseUrl);
    if (base == null) return false;
    final scheme = base.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') return false;
    if (uri.host.isEmpty) return false;
    return _isSameOrigin(base, uri);
  }

  static const _sensitiveHeaderNames = {
    'authorization',
    'proxy-authorization',
    'cookie',
    'referer',
    'origin',
    'x-api-key',
    'x-auth-token',
    'x-csrf-token',
    'x-requested-with',
  };

  void _ensureHttpScheme(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      throw JwxtException(
        'UNSUPPORTED_SCHEME',
        '不支持的地址协议：${scheme.isEmpty ? '空' : scheme}',
      );
    }
  }

  /// 返回需要拒绝的重定向错误；[from] 到 [to] 为 HTTPS→HTTP 降级，
  /// 或带请求体/非 GET、HEAD 请求跨源跳转时拒绝。
  @visibleForTesting
  static JwxtException? checkRedirect(
    Uri from,
    Uri to, {
    required bool hasBody,
    required String verb,
  }) {
    if (from.scheme.toLowerCase() == 'https' &&
        to.scheme.toLowerCase() == 'http') {
      return JwxtException(
        'UNTRUSTED_REDIRECT',
        '已拒绝从 HTTPS 降级到 HTTP 的重定向',
      );
    }
    if (!_isSameOriginUri(from, to) &&
        (hasBody || (verb != 'GET' && verb != 'HEAD'))) {
      return JwxtException(
        'UNTRUSTED_REDIRECT',
        '教务系统重定向到其他站点，已拒绝提交内容',
      );
    }
    return null;
  }

  static bool _isSameOriginUri(Uri a, Uri b) {
    final schemeA = a.scheme.toLowerCase();
    final schemeB = b.scheme.toLowerCase();
    if (schemeA != schemeB) return false;
    final hostA = a.host.toLowerCase();
    final hostB = b.host.toLowerCase();
    if (hostA.isEmpty || hostA != hostB) return false;
    return _effectivePort(a) == _effectivePort(b);
  }

  String get _cookieHeader =>
      _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

  Map<String, String> exportCookies() => Map<String, String>.from(_cookies);

  void importCookies(Map<String, String> cookies) {
    _cookies
      ..clear()
      ..addEntries(
        cookies.entries.where(
          (entry) => entry.key.isNotEmpty && entry.value.isNotEmpty,
        ),
      );
  }

  void _storeCookies(HttpClientResponse res) {
    var changed = false;
    res.headers.forEach((name, values) {
      if (name.toLowerCase() != 'set-cookie') return;
      for (final raw in values) {
        final pair = raw.split(';').first;
        final idx = pair.indexOf('=');
        if (idx <= 0) continue;
        final key = pair.substring(0, idx).trim();
        final value = pair.substring(idx + 1).trim();
        if (key.isEmpty) continue;
        if (value.isEmpty || value == 'deleted' || value == 'expired') {
          if (_cookies.remove(key) != null) changed = true;
        } else if (_cookies[key] != value) {
          _cookies[key] = value;
          changed = true;
        }
      }
    });
    if (changed) onCookiesChanged?.call(exportCookies());
  }

  /// 判断响应是否已被重定向到登录页或返回“登录已失效”状态。
  bool isLoginResponse(JwxtResponse res) {
    if (res.statusCode == 901 || res.statusCode == 401) return true;
    final path = res.uri.path.toLowerCase();
    if (path.contains('login_slogin')) return true;
    final type = (res.contentType ?? '').toLowerCase();
    if (type.startsWith('image/') ||
        type.startsWith('application/pdf') ||
        res.bytes.length > 65536) {
      return false;
    }
    final text = res.text;
    final head = text.length > 4096 ? text.substring(0, 4096) : text;
    return head.contains('id="loginForm"') ||
        (head.contains('csrftoken') && head.contains('login_slogin'));
  }

  Future<JwxtResponse> request(
    String pathOrUrl, {
    String method = 'GET',
    Map<String, String>? form,
    Map<String, String>? headers,
    String? referer,
  }) async {
    var uri = absolute(pathOrUrl);
    _ensureHttpScheme(uri);
    var verb = method.toUpperCase();
    var body = form == null ? null : Uri(queryParameters: form).query;
    final activeHeaders = headers == null
        ? <String, String>{}
        : Map<String, String>.from(headers);

    try {
      for (var hop = 0; hop < 6; hop++) {
        final req = await _http.openUrl(verb, uri).timeout(_timeout);
        req.followRedirects = false;
        req.headers.set(HttpHeaders.userAgentHeader, _ua);
        req.headers.set(
          HttpHeaders.acceptHeader,
          'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
        );
        req.headers.set(
          HttpHeaders.acceptLanguageHeader,
          'zh-CN,zh;q=0.9,en;q=0.6',
        );
        final sendCookies = _allowsCookies(uri);
        if (sendCookies && _cookieHeader.isNotEmpty) {
          req.headers.set(HttpHeaders.cookieHeader, _cookieHeader);
        }
        if (sendCookies && referer != null) {
          req.headers.set(HttpHeaders.refererHeader, referer);
        }
        activeHeaders.forEach((k, v) => req.headers.set(k, v));
        if (body != null) {
          final bodyBytes = utf8.encode(body);
          req.contentLength = bodyBytes.length;
          req.add(bodyBytes);
        }

        final res = await req.close().timeout(_timeout);
        if (sendCookies) _storeCookies(res);

        if (res.statusCode >= 300 && res.statusCode < 400) {
          final location = res.headers.value(HttpHeaders.locationHeader);
          if (location == null || location.isEmpty) {
            final bytes = await _readBytes(res);
            return JwxtResponse(
              statusCode: res.statusCode,
              uri: uri,
              headers: res.headers,
              bytes: bytes,
            );
          }
          final nextUri = uri.resolve(location);
          _ensureHttpScheme(nextUri);
          final redirectError = checkRedirect(
            uri,
            nextUri,
            hasBody: body != null,
            verb: verb,
          );
          if (redirectError != null) {
            await _drainResponse(res);
            throw redirectError;
          }
          final sameOrigin = _isSameOrigin(uri, nextUri);
          await _drainResponse(res);
          if (!sameOrigin) {
            activeHeaders.removeWhere(
              (name, _) =>
                  _sensitiveHeaderNames.contains(name.toLowerCase()),
            );
          }
          uri = nextUri;
          if (res.statusCode == 303 ||
              (res.statusCode == 302 && verb == 'POST')) {
            verb = 'GET';
            body = null;
          }
          continue;
        }

        final bytes = await _readBytes(res);
        return JwxtResponse(
          statusCode: res.statusCode,
          uri: uri,
          headers: res.headers,
          bytes: bytes,
        );
      }
    } on SocketException catch (e) {
      throw JwxtException('NETWORK', '无法连接教务系统：${e.message}');
    } on TimeoutException {
      throw JwxtException('TIMEOUT', '连接教务系统超时，请稍后重试');
    } on HandshakeException catch (e) {
      throw JwxtException('NETWORK', 'TLS 连接失败：${e.message}');
    }

    throw JwxtException('TOO_MANY_REDIRECTS', '教务系统重定向次数过多');
  }

  Future<void> _drainResponse(HttpClientResponse res) async {
    try {
      await res.drain<void>().timeout(_timeout);
    } catch (_) {
      // 丢弃重定向响应体仅用于释放连接，读取失败不影响后续跳转。
    }
  }

  Future<Uint8List> _readBytes(HttpClientResponse res) async {
    return res
        .fold<Uint8List>(Uint8List(0), (previous, element) {
          final merged = Uint8List(previous.length + element.length);
          merged.setRange(0, previous.length, previous);
          merged.setRange(previous.length, merged.length, element);
          return merged;
        })
        .timeout(_timeout);
  }

  Future<JwxtResponse> get(
    String pathOrUrl, {
    String? referer,
    Map<String, String>? headers,
  }) {
    return request(
      pathOrUrl,
      method: 'GET',
      referer: referer,
      headers: headers,
    );
  }

  Future<JwxtResponse> postForm(
    String pathOrUrl,
    Map<String, String> form, {
    String? referer,
    Map<String, String>? headers,
  }) {
    return request(
      pathOrUrl,
      method: 'POST',
      form: form,
      referer: referer,
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        ...?headers,
      },
    );
  }

  void close() {
    _http.close(force: true);
  }

  Future<Profile> login(String username, String password) async {
    if (username.isEmpty || password.isEmpty) {
      throw JwxtException('EMPTY_CREDENTIALS', '请输入学号和密码');
    }
    _cookies.clear();

    const loginPath = '/jwglxt/xtgl/login_slogin.html';
    final page = await get(loginPath, referer: '$baseUrl/');
    if (page.statusCode != 200 || !page.text.contains('login_slogin')) {
      throw JwxtException('PAGE_UNREACHABLE', '教务系统登录页无法访问，请确认网络或系统是否维护中');
    }

    final doc = html_parser.parse(page.text);
    final csrf =
        doc.querySelector('input[name="csrftoken"]')?.attributes['value'] ?? '';
    if (csrf.isEmpty) {
      throw JwxtException('NO_CSRF', '未获取到登录令牌（csrftoken），教务系统可能已改版');
    }

    final hidden = <String, String>{};
    final form =
        doc.querySelector('form#loginForm') ??
        doc.querySelector('form[action*="login_slogin"]');
    final inputs =
        form?.querySelectorAll('input[type="hidden"][name]') ??
        doc.querySelectorAll('input[type="hidden"][name]');
    for (final input in inputs) {
      final name = input.attributes['name'];
      if (name != null) hidden[name] = input.attributes['value'] ?? '';
    }
    hidden.remove('mm');

    final pkRes = await get(
      '/jwglxt/xtgl/login_getPublicKey.html?time=${DateTime.now().millisecondsSinceEpoch}',
      referer: absolute(loginPath).toString(),
      headers: {
        'X-Requested-With': 'XMLHttpRequest',
        'Accept': 'application/json, text/javascript, */*; q=0.01',
      },
    );

    Map<String, dynamic> pk;
    try {
      pk = jsonDecode(pkRes.text) as Map<String, dynamic>;
    } catch (_) {
      throw JwxtException('NO_PUBLIC_KEY', '获取登录公钥失败，教务系统可能已改版');
    }

    final encrypted = encryptPassword(
      password,
      pk['modulus'] as String,
      pk['exponent'] as String,
    );

    final payload = <String, String>{
      ...hidden,
      'yhm': username,
      'mm': encrypted,
      'csrftoken': csrf,
      'language': hidden['language'] ?? 'zh_CN',
    };

    final res = await postForm(
      loginPath,
      payload,
      referer: absolute(loginPath).toString(),
      headers: {'Origin': baseUrl},
    );

    final text = res.text;
    final tips =
        html_parser.parse(text).querySelector('#tips')?.text.trim() ?? '';
    final both = text + tips;

    if (RegExp(r'用户名或密码错误|密码错误|用户名不存在|用户不存在|账号不存在|密码不正确').hasMatch(both)) {
      throw JwxtException(
        'BAD_CREDENTIALS',
        tips.isNotEmpty ? tips : '学号或密码错误',
      );
    }
    if (RegExp(r'超过最大登录失败次数|账号已被锁定|账号被锁定|密码错误次数过多|请.*秒后再登').hasMatch(both)) {
      throw JwxtException(
        'LOCKED',
        tips.isNotEmpty ? tips : '登录失败次数过多，账号被临时锁定，请稍后再试',
      );
    }
    if (RegExp(r'验证码').hasMatch(text) && RegExp(r'错误|不正确').hasMatch(text)) {
      throw JwxtException('CAPTCHA', tips.isNotEmpty ? tips : '需要验证码，当前版本未支持');
    }
    if (RegExp(r'用户协议|同意').hasMatch(text) &&
        RegExp(r'login_slogin').hasMatch(res.uri.toString())) {
      throw JwxtException(
        'AGREEMENT_REQUIRED',
        '该账号需要先同意用户协议或修改初始密码，请先在浏览器登录一次',
      );
    }

    if (!await verifySession()) {
      throw JwxtException(
        'LOGIN_FAILED',
        tips.isNotEmpty ? tips : '登录未成功，请检查学号密码或教务系统状态',
      );
    }

    return fetchProfile(username);
  }

  Future<bool> verifySession() async {
    final res = await get(
      '/jwglxt/xtgl/index_initMenu.html',
      headers: {
        'X-Requested-With': 'XMLHttpRequest',
        'Accept': 'application/json, text/javascript, */*; q=0.01',
      },
    );
    if (isLoginResponse(res)) return false;
    if (res.statusCode != 200) return false;
    if (RegExp(r'login_slogin|用户登录').hasMatch(res.uri.toString())) return false;
    final text = res.text.trim();
    if (text.isEmpty) return false;
    if (RegExp(r'^\s*<!DOCTYPE html', caseSensitive: false).hasMatch(text) &&
        RegExp(r'用户登录').hasMatch(text)) {
      return false;
    }
    return true;
  }

  Future<Profile> fetchProfile(String username) async {
    var xh = username;
    var xm = '';
    const sources = [
      '/jwglxt/xtgl/index_initMenu.html',
      '/jwglxt/xtgl/index.html',
    ];

    for (final path in sources) {
      try {
        final res = await get(
          path,
          headers: {
            'X-Requested-With': 'XMLHttpRequest',
            'Accept': 'application/json, text/javascript, */*; q=0.01',
          },
        );
        final text = res.text;
        if (xm.isEmpty) {
          final m =
              RegExp(r'<span[^>]*id="xm"[^>]*>([^<]{2,20})</span>')
                  .firstMatch(text) ??
              RegExp(r'姓\s*名[：:]\s*([\u4e00-\u9fa5·]{2,8})').firstMatch(text) ??
              RegExp(r'"xm"\s*:\s*"([^"]{2,20})"').firstMatch(text);
          if (m != null) xm = m.group(1)!.trim();
        }
        if (RegExp(r'^\d+$').hasMatch(xh)) {
          final m =
              RegExp(r'<span[^>]*id="xh"[^>]*>([^<]{4,20})</span>')
                  .firstMatch(text) ??
              RegExp(r'学\s*号[：:]\s*([A-Za-z0-9]{4,20})').firstMatch(text) ??
              RegExp(r'"xh"\s*:\s*"([^"]{4,20})"').firstMatch(text);
          if (m != null) xh = m.group(1)!.trim();
        }
        if (xm.isNotEmpty) break;
      } catch (_) {
        // 取不到不影响主流程
      }
    }
    return Profile(xh: xh, xm: xm);
  }
}
