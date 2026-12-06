import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import 'electricity_models.dart';

const electricityBaseUrl = 'https://ytlg.yitsd.edu.cn/basic/prepayment';
const electricityOfficialUrl = 'https://ytlg.yitsd.edu.cn/pay/#/';
const electricityUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36';

class ElectricityException implements Exception {
  const ElectricityException(this.code, this.message, {this.statusCode});

  final String code;
  final String message;
  final int? statusCode;

  bool get sessionInvalid =>
      statusCode == 401 ||
      code == '401' ||
      message.contains('登录') ||
      message.contains('认证失败');

  @override
  String toString() => message;
}

class ElectricityClient {
  ElectricityClient({this.baseUrl = electricityBaseUrl, HttpClient? httpClient})
    : _http =
          httpClient ??
          (HttpClient()..connectionTimeout = const Duration(seconds: 15));

  final String baseUrl;
  final HttpClient _http;
  static const _timeout = Duration(seconds: 25);

  void close() => _http.close(force: true);

  Future<List<ElectricityProject>> searchProjects() async {
    final json = await _request('POST', '/app/searchAllProject', body: {});
    return parseElectricityProjects(json['data']);
  }

  Future<List<ElectricityRoom>> searchRooms({
    required String roomNo,
    required String projectId,
  }) async {
    final query = roomNo.trim();
    if (query.isEmpty) return const [];
    final json = await _request(
      'POST',
      '/app/searchAllRoomNo',
      body: {'roomNo': query, 'projectId': projectId},
    );
    return parseElectricityRooms(json['data']);
  }

  Future<String> createRoomToken(ElectricityRoom room) async {
    if (room.remark.isEmpty) {
      throw const ElectricityException('EMPTY_REMARK', '该宿舍缺少绑定信息');
    }
    final json = await _request(
      'POST',
      '/app/saveToken',
      body: {'param': room.remark},
    );
    final token = _text(json['data']);
    if (token.isEmpty) {
      throw const ElectricityException('EMPTY_TOKEN', '未能获取电费查询令牌');
    }
    return token;
  }

  Future<List<ElectricityMeter>> loadMeters(String token) async {
    final json = await _request('GET', '/app/MainInfoSushe', token: token);
    return parseElectricityMeters(json['data']);
  }

  Future<String> createAlipayPayment({
    required String token,
    required String meterId,
    required int amountCents,
  }) async {
    if (amountCents <= 0) {
      throw const ElectricityException('INVALID_AMOUNT', '充值金额必须大于 0');
    }
    final json = await _request(
      'POST',
      '/ali_pay/wap_pay',
      token: token,
      body: {'money': amountCents, 'meterId': meterId, 'projectType': 2},
    );
    final data = json['data'];
    final body = data is Map ? _text(data['body']) : '';
    if (body.isEmpty) {
      throw const ElectricityException('EMPTY_PAY_URL', '未获取到支付宝支付链接');
    }
    return body;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Object? body,
    String? token,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    HttpClientRequest? request;
    try {
      request = await _http.openUrl(method, uri).timeout(_timeout);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.userAgentHeader, electricityUserAgent);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json; charset=utf-8',
      );
      request.headers.set('Origin', 'https://ytlg.yitsd.edu.cn');
      request.headers.set(
        HttpHeaders.refererHeader,
        'https://ytlg.yitsd.edu.cn/pay/',
      );
      request.headers.set('Csrftoken', _createCsrfToken());
      if (token != null && token.isNotEmpty) {
        request.headers.set('token', token);
      }
      if (body != null) {
        request.write(jsonEncode(body));
      }

      final response = await request.close().timeout(_timeout);
      final bytes = await response
          .fold<List<int>>(<int>[], (previous, chunk) {
            previous.addAll(chunk);
            return previous;
          })
          .timeout(_timeout);
      final text = utf8.decode(bytes, allowMalformed: true);
      if (response.statusCode != 200) {
        Map<String, dynamic>? errorJson;
        try {
          final decodedError = jsonDecode(text);
          if (decodedError is Map) {
            errorJson = decodedError.map(
              (key, value) => MapEntry('$key', value),
            );
          }
        } on FormatException {
          // 非 JSON 错误页保留 HTTP 文案。
        }
        final message = _text(errorJson?['errorMsg']);
        throw ElectricityException(
          _text(errorJson?['errorCode']).isEmpty
              ? 'HTTP_${response.statusCode}'
              : _text(errorJson?['errorCode']),
          message.isEmpty ? _httpMessage(response.statusCode) : message,
          statusCode: response.statusCode,
        );
      }
      final decoded = jsonDecode(text);
      if (decoded is! Map) {
        throw const ElectricityException('BAD_RESPONSE', '电费系统返回格式异常');
      }
      final json = decoded.map((key, value) => MapEntry('$key', value));
      final success = _text(json['success']);
      if (success != '1') {
        throw ElectricityException(
          _text(json['errorCode']),
          _text(json['errorMsg']).isEmpty
              ? '电费系统请求失败'
              : _text(json['errorMsg']),
        );
      }
      return json;
    } on ElectricityException {
      rethrow;
    } on TimeoutException {
      throw const ElectricityException('TIMEOUT', '连接电费系统超时，请稍后重试');
    } on SocketException catch (e) {
      throw ElectricityException('NETWORK', '无法连接电费系统：${e.message}');
    } on HandshakeException catch (e) {
      throw ElectricityException('NETWORK', 'TLS 连接失败：${e.message}');
    } on FormatException {
      throw const ElectricityException('BAD_RESPONSE', '电费系统返回格式异常');
    } finally {
      request?.abort();
    }
  }

  String _httpMessage(int statusCode) {
    if (statusCode == 401) return '登录已过期，请重新绑定宿舍';
    if (statusCode == 403) return '没有权限访问该电费数据';
    if (statusCode == 404) return '电费接口不存在';
    return '电费系统请求失败（HTTP $statusCode）';
  }
}

String _createCsrfToken() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((value) => value.toRadixString(16).padLeft(2, '0'))
      .join();
  final uuid =
      '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
  final key = Uint8List.fromList(utf8.encode('1234567890123456'));
  final plain = utf8.encode(
    'acrel$uuid:${DateTime.now().millisecondsSinceEpoch}',
  );
  final padded = Uint8List(((plain.length + 15) ~/ 16) * 16)..setAll(0, plain);
  final cipher = CBCBlockCipher(AESEngine())
    ..init(true, ParametersWithIV(KeyParameter(key), key));
  final encrypted = Uint8List(padded.length);
  for (var offset = 0; offset < padded.length; offset += 16) {
    cipher.processBlock(padded, offset, encrypted, offset);
  }
  return base64Encode(encrypted);
}

int yuanToCents(String text) {
  final value = double.tryParse(text.trim());
  if (value == null || value <= 0) {
    throw const ElectricityException('INVALID_AMOUNT', '请输入有效的充值金额');
  }
  return (value * 100).round();
}

String _text(Object? value) {
  if (value == null) return '';
  if (value is num) return value.toString();
  return value.toString().trim();
}
