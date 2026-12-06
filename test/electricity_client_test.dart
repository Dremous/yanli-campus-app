import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/electricity/electricity_client.dart';

void main() {
  late HttpServer server;
  final requests = <String, Map<String, dynamic>>{};
  final headers = <String, Map<String, String>>{};

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final path = request.uri.path;
      final body = await utf8.decoder.bind(request).join();
      requests[path] = body.isEmpty
          ? const {}
          : (jsonDecode(body) as Map).map((k, v) => MapEntry('$k', v));
      final requestHeaders = <String, String>{};
      request.headers.forEach((name, values) {
        requestHeaders[name] = values.join(',');
      });
      headers[path] = requestHeaders;
      request.response.headers.contentType = ContentType.json;
      if (path == '/app/searchAllProject') {
        request.response.write(
          jsonEncode({
            'success': '1',
            'data': [
              {'id': '1', 'projectName': '烟台理工学院'},
            ],
          }),
        );
      } else if (path == '/app/searchAllRoomNo') {
        request.response.write(
          jsonEncode({
            'success': '1',
            'data': [
              {
                'id': '6428',
                'roomNo': '1#南-1-101',
                'projectId': 1,
                'projectName': '烟台理工学院',
                'topName': '1#宿舍南区_1#南1层',
                'account': '19.52',
                'remark': '{"id":6428,"username":"1#南-1-101"}',
              },
            ],
          }),
        );
      } else if (path == '/app/saveToken') {
        request.response.write(
          jsonEncode({'success': '1', 'data': 'userweb_v1:test-token'}),
        );
      } else if (path == '/app/MainInfoSushe') {
        if (headers[path]?['token'] == 'expired') {
          request.response.statusCode = 401;
          request.response.write(
            jsonEncode({
              'success': '0',
              'errorCode': '10017',
              'errorMsg': '认证失败',
              'data': null,
            }),
          );
        } else {
          request.response.write(
            jsonEncode({
              'success': '1',
              'data': [
                {
                  'meterID': '7953',
                  'roomID': '6428',
                  'roomNo': '1#南-1-101',
                  'meterType': '1',
                  'meterSN': '01002',
                  'money': '19.52',
                  'dayUse': '0.02',
                  'unit': 'kW·h',
                  'circuitContent': '[{"回路0":"空调"}]',
                  'feeType': 0,
                  'unConnect': 'false',
                  'openOrClose': true,
                },
              ],
            }),
          );
        }
      } else if (path == '/ali_pay/wap_pay') {
        if (requests[path]?['meterId'] == 'missing') {
          request.response.write(
            jsonEncode({
              'success': '0',
              'errorCode': 'NO_METER',
              'errorMsg': '电表不存在',
            }),
          );
        } else {
          request.response.write(
            jsonEncode({
              'success': '1',
              'data': {'body': 'https://openapi.alipay.com/gateway.do?test=1'},
            }),
          );
        }
      } else {
        request.response.statusCode = 404;
        request.response.write(jsonEncode({'success': '0'}));
      }
      await request.response.close();
    });
  });

  tearDownAll(() async {
    await server.close(force: true);
  });

  ElectricityClient client() =>
      ElectricityClient(baseUrl: 'http://127.0.0.1:${server.port}');

  test('按接口协议查询项目、宿舍和电表', () async {
    final api = client();
    final projects = await api.searchProjects();
    expect(projects.single.name, '烟台理工学院');

    final rooms = await api.searchRooms(roomNo: '1#南-1-101', projectId: '1');
    expect(rooms.single.roomNo, '1#南-1-101');
    expect(requests['/app/searchAllRoomNo']?['projectId'], '1');

    final token = await api.createRoomToken(rooms.single);
    expect(token, 'userweb_v1:test-token');
    expect(requests['/app/saveToken']?['param'], contains('1#南-1-101'));

    final meters = await api.loadMeters(token);
    expect(meters.single.title, '空调电费');
    expect(headers['/app/MainInfoSushe']?['token'], token);
    expect(headers['/app/MainInfoSushe']?['csrftoken'], isNotEmpty);
    api.close();
  });

  test('支付宝下单金额按分提交并返回收银台链接', () async {
    final api = client();
    final url = await api.createAlipayPayment(
      token: 'userweb_v1:test-token',
      meterId: '7953',
      amountCents: 2050,
    );
    expect(url, startsWith('https://openapi.alipay.com'));
    expect(requests['/ali_pay/wap_pay']?['money'], 2050);
    expect(requests['/ali_pay/wap_pay']?['meterId'], '7953');
    expect(requests['/ali_pay/wap_pay']?['projectType'], 2);
    expect(headers['/ali_pay/wap_pay']?['csrftoken'], isNotEmpty);
    api.close();
  });

  test('业务错误与非法金额转换为异常', () async {
    final api = client();
    expect(
      () => api.createAlipayPayment(
        token: 'bad',
        meterId: 'missing',
        amountCents: 100,
      ),
      throwsA(
        isA<ElectricityException>().having(
          (error) => error.code,
          'errorCode',
          'NO_METER',
        ),
      ),
    );
    expect(
      () => api.createAlipayPayment(
        token: 'bad',
        meterId: '7953',
        amountCents: 0,
      ),
      throwsA(isA<ElectricityException>()),
    );
    final expiredApi = client();
    expect(
      () => expiredApi.loadMeters('expired'),
      throwsA(
        isA<ElectricityException>()
            .having((error) => error.code, 'errorCode', '10017')
            .having((error) => error.message, 'message', '认证失败')
            .having((error) => error.sessionInvalid, 'sessionInvalid', isTrue),
      ),
    );
    expiredApi.close();
    api.close();
  });
}
