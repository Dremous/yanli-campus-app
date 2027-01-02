import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/jwxt/client.dart';
import 'package:yanli_campus/jwxt/errors.dart';

void main() {
  late HttpServer sameHostServer;
  late HttpServer otherHostServer;

  setUp(() async {
    sameHostServer = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    otherHostServer = await HttpServer.bind(InternetAddress.anyIPv4, 0);

    sameHostServer.listen((request) async {
      final path = request.uri.path;
      if (path == '/cross') {
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          'http://127.0.0.2:${otherHostServer.port}/target',
        );
      } else if (path == '/same-redirect') {
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(HttpHeaders.locationHeader, '/same');
      } else if (path == '/bad-redirect') {
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          'file:///etc/passwd',
        );
      } else {
        request.response.write(
          request.headers.value(HttpHeaders.cookieHeader) ?? '',
        );
      }
      await request.response.close();
    });

    otherHostServer.listen((request) async {
      request.response.headers.set(
        HttpHeaders.setCookieHeader,
        'EVIL=1; Path=/',
      );
      request.response.write(
        request.headers.value(HttpHeaders.cookieHeader) ?? '',
      );
      await request.response.close();
    });
  });

  tearDown(() async {
    await sameHostServer.close(force: true);
    await otherHostServer.close(force: true);
  });

  test('同主机请求与同主机重定向携带 Cookie', () async {
    final client = JwxtClient(baseUrl: 'http://127.0.0.1:${sameHostServer.port}')
      ..importCookies({'JSESSIONID': 'secret'});
    addTearDown(client.close);

    final direct = await client.get('/same');
    expect(direct.statusCode, 200);
    expect(direct.text, 'JSESSIONID=secret');

    final redirected = await client.get('/same-redirect');
    expect(redirected.statusCode, 200);
    expect(redirected.text, 'JSESSIONID=secret');
  });

  test('跨主机重定向与外部资源不携带 Cookie，也不接收对方的 Set-Cookie', () async {
    final client = JwxtClient(baseUrl: 'http://127.0.0.1:${sameHostServer.port}')
      ..importCookies({'JSESSIONID': 'secret'});
    addTearDown(client.close);

    final redirected = await client.get('/cross');
    expect(redirected.statusCode, 200);
    expect(redirected.text, isEmpty);
    expect(client.exportCookies().containsKey('EVIL'), isFalse);

    final external = await client.get(
      'http://127.0.0.2:${otherHostServer.port}/target',
    );
    expect(external.statusCode, 200);
    expect(external.text, isEmpty);
    expect(client.exportCookies().containsKey('EVIL'), isFalse);
  });

  test('HTTPS 基地址不会把 Cookie 发送到同主机的 HTTP 地址', () async {
    final client = JwxtClient(baseUrl: 'https://127.0.0.1:${sameHostServer.port}')
      ..importCookies({'JSESSIONID': 'secret'});
    addTearDown(client.close);

    final plain = await client.get(
      'http://127.0.0.1:${sameHostServer.port}/same',
    );
    expect(plain.statusCode, 200);
    expect(plain.text, isEmpty);
  });

  test('拒绝非 http/https 资源协议与协议降级重定向', () async {
    final client = JwxtClient(baseUrl: 'http://127.0.0.1:${sameHostServer.port}');
    addTearDown(client.close);

    final matcher = isA<JwxtException>().having(
      (e) => e.code,
      'code',
      'UNSUPPORTED_SCHEME',
    );
    await expectLater(client.get('ftp://127.0.0.1/file'), throwsA(matcher));
    await expectLater(client.get('javascript:alert(1)'), throwsA(matcher));
    await expectLater(client.get('/bad-redirect'), throwsA(matcher));
  });
}
