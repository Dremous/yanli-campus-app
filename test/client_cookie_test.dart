import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/jwxt/client.dart';
import 'package:yanli_campus/jwxt/errors.dart';

void main() {
  late HttpServer sameHostServer;
  late HttpServer otherHostServer;
  late int otherRequests;

  setUp(() async {
    otherRequests = 0;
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
      } else if (path == '/cross-307-post' || path == '/cross-307-get-body') {
        await request.drain<void>();
        request.response.statusCode =
            path == '/cross-307-get-body' || path.contains('307')
            ? HttpStatus.temporaryRedirect
            : HttpStatus.found;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          'http://127.0.0.2:${otherHostServer.port}/target',
        );
      } else if (path == '/cross-302-post') {
        await request.drain<void>();
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          'http://127.0.0.2:${otherHostServer.port}/target',
        );
      } else if (path == '/cross-headers') {
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          'http://127.0.0.2:${otherHostServer.port}/echo-headers',
        );
      } else if (path == '/same-307-post') {
        await request.drain<void>();
        request.response.statusCode = HttpStatus.temporaryRedirect;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          '/echo-post',
        );
      } else if (path == '/echo-post') {
        final body = await utf8.decoder.bind(request).join();
        request.response.write('${request.method}|$body');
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
      otherRequests++;
      final headers = <String, String>{};
      request.headers.forEach((name, values) {
        headers[name.toLowerCase()] = values.join(', ');
      });
      if (request.uri.path == '/echo-headers') {
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode({'method': request.method, 'headers': headers}),
        );
      } else {
        request.response.headers.set(
          HttpHeaders.setCookieHeader,
          'EVIL=1; Path=/',
        );
        request.response.write(
          request.headers.value(HttpHeaders.cookieHeader) ?? '',
        );
      }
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

  test('拒绝非 http/https 资源协议', () async {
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

  test('同主机不同端口不视为同源，不携带 Cookie', () async {
    final client = JwxtClient(
      baseUrl: 'http://127.0.0.1:${sameHostServer.port}',
    )..importCookies({'JSESSIONID': 'secret'});
    addTearDown(client.close);

    final res = await client.get('http://127.0.0.1:${otherHostServer.port}/target');
    expect(res.statusCode, 200);
    expect(res.text, isEmpty);
  });

  test('拒绝 HTTPS 降级到 HTTP 的重定向', () {
    final downgrade = JwxtClient.checkRedirect(
      Uri.parse('https://jwxt.example/login'),
      Uri.parse('http://jwxt.example/home'),
      hasBody: false,
      verb: 'GET',
    );
    expect(downgrade?.code, 'UNTRUSTED_REDIRECT');
    expect(downgrade?.message, contains('HTTPS'));

    expect(
      JwxtClient.checkRedirect(
        Uri.parse('https://jwxt.example/a'),
        Uri.parse('https://jwxt.example/b'),
        hasBody: false,
        verb: 'GET',
      ),
      isNull,
    );
    expect(
      JwxtClient.checkRedirect(
        Uri.parse('http://jwxt.example/a'),
        Uri.parse('https://jwxt.example/b'),
        hasBody: false,
        verb: 'GET',
      ),
      isNull,
    );
  });

  test('跨主机 POST 重定向会被拒绝，表单内容不会发往目标站点', () async {
    final client = JwxtClient(
      baseUrl: 'http://127.0.0.1:${sameHostServer.port}',
    );
    addTearDown(client.close);
    final matcher = isA<JwxtException>().having(
      (e) => e.code,
      'code',
      'UNTRUSTED_REDIRECT',
    );

    for (final path in ['/cross-302-post', '/cross-307-post']) {
      await expectLater(
        client.postForm(path, {'username': 'u', 'password': 'secret'}),
        throwsA(matcher),
      );
    }
    expect(otherRequests, 0);
  });

  test('带表单请求体的 GET 跨主机重定向会被拒绝', () async {
    final client = JwxtClient(
      baseUrl: 'http://127.0.0.1:${sameHostServer.port}',
    );
    addTearDown(client.close);
    final matcher = isA<JwxtException>().having(
      (e) => e.code,
      'code',
      'UNTRUSTED_REDIRECT',
    );

    await expectLater(
      client.request(
        '/cross-307-get-body',
        method: 'GET',
        form: {'token': 'secret'},
      ),
      throwsA(matcher),
    );
    expect(otherRequests, 0);
  });

  test('同源 307 重定向保留 POST 方法与表单内容', () async {
    final client = JwxtClient(
      baseUrl: 'http://127.0.0.1:${sameHostServer.port}',
    );
    addTearDown(client.close);

    final res = await client.postForm('/same-307-post', {
      'username': 'u',
      'password': 'secret',
    });
    expect(res.statusCode, 200);
    expect(res.text, startsWith('POST|'));
    expect(res.text, contains('username=u'));
    expect(res.text, contains('password=secret'));
  });

  test('跨主机 GET 重定向不转发敏感请求头', () async {
    final client = JwxtClient(
      baseUrl: 'http://127.0.0.1:${sameHostServer.port}',
    )..importCookies({'JSESSIONID': 'secret'});
    addTearDown(client.close);

    final res = await client.get(
      '/cross-headers',
      headers: {
        'Authorization': 'Bearer secret',
        'Proxy-Authorization': 'Basic secret',
        'Cookie': 'MANUAL=secret',
        'Referer': 'https://jwxt.example/private',
        'Origin': 'https://jwxt.example',
        'X-Requested-With': 'XMLHttpRequest',
        'X-Api-Key': 'secret',
        'X-Csrf-Token': 'secret',
        'Accept': 'application/json',
      },
    );
    expect(res.statusCode, 200);
    final decoded = jsonDecode(res.text) as Map<String, dynamic>;
    final headers = (decoded['headers'] as Map).cast<String, dynamic>();
    for (final name in [
      'authorization',
      'proxy-authorization',
      'cookie',
      'referer',
      'origin',
      'x-requested-with',
      'x-api-key',
      'x-csrf-token',
    ]) {
      expect(headers.containsKey(name), isFalse, reason: name);
    }
    expect(headers['accept'], 'application/json');
  });
}
