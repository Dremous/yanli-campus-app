import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/jwxt/client.dart';
import 'package:yanli_campus/jwxt/errors.dart';
import 'package:yanli_campus/jwxt/service.dart';

const _gradePage =
    '<html><head><script src="cjcx_cxDgXscj.js"></script></head><body>cjcx</body></html>';

String _gradeJson(List<Map<String, String>> items) => jsonEncode({
  'totalResult': '${items.length}',
  'items': items,
});

final _sampleItem = {
  'kcmc': '测试课程',
  'xnmmc': '2026-2027',
  'xqmmc': '1',
  'kch': 'A1001',
  'cj': '90',
  'xf': '2',
  'jd': '4.0',
};

void main() {
  test('成绩接口携带完整参数并解析返回记录', () async {
    final posts = <String>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (req.uri.path.endsWith('cjcx_cxDgXscj.html')) {
        req.response.headers.contentType = ContentType.html;
        req.response.write(_gradePage);
      } else if (req.uri.path.endsWith('cjcx_cxXsgrcj.html')) {
        posts.add('${req.uri} ${await utf8.decoder.bind(req).join()}');
        req.response.headers.contentType = ContentType.json;
        req.response.write(_gradeJson([_sampleItem]));
      }
      await req.response.close();
    });
    addTearDown(() => server.close(force: true));

    final client = JwxtClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
    );
    final data = await loadGrades(client);
    client.close();

    expect(data.records, hasLength(1));
    expect(data.records.first.courseName, '测试课程');
    expect(data.records.first.score, 90);
    expect(posts, hasLength(1));
    expect(posts.first, contains('gnmkdm=N305005'));
    expect(posts.first, contains('queryModel.sortOrder=asc'));
    expect(posts.first, contains('queryModel.showCount=100'));
  });

  test('成绩接口首次返回非 JSON 时回退到默认分页参数', () async {
    final posts = <String>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (req.uri.path.endsWith('cjcx_cxDgXscj.html')) {
        req.response.headers.contentType = ContentType.html;
        req.response.write(_gradePage);
      } else if (req.uri.path.endsWith('cjcx_cxXsgrcj.html')) {
        final body = await utf8.decoder.bind(req).join();
        posts.add('${req.uri} $body');
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          posts.length == 1
              ? '<html>系统繁忙</html>'
              : _gradeJson([_sampleItem]),
        );
      }
      await req.response.close();
    });
    addTearDown(() => server.close(force: true));

    final client = JwxtClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
    );
    final data = await loadGrades(client);
    client.close();

    expect(data.records, hasLength(1));
    expect(posts, hasLength(2));
    expect(posts.first, contains('queryModel.showCount=100'));
    expect(posts.last, contains('queryModel.showCount=20'));
    expect(posts.last, isNot(contains('queryModel.sortOrder')));
  });

  test('被重定向到登录页时抛出 SESSION_EXPIRED', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (req.uri.path.endsWith('cjcx_cxDgXscj.html')) {
        req.response.statusCode = HttpStatus.found;
        req.response.headers.set(
          HttpHeaders.locationHeader,
          '/jwglxt/xtgl/login_slogin.html',
        );
      } else {
        req.response.headers.contentType = ContentType.html;
        req.response.write(
          '<html><input name="csrftoken" value="x">'
          '<form id="loginForm" action="login_slogin"></form></html>',
        );
      }
      await req.response.close();
    });
    addTearDown(() => server.close(force: true));

    final client = JwxtClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
    );
    await expectLater(
      loadGrades(client),
      throwsA(
        isA<JwxtException>().having((e) => e.code, 'code', 'SESSION_EXPIRED'),
      ),
    );
    client.close();
  });

  test('服务端轮换 Cookie 时通知回调', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      req.response.headers.add(
        HttpHeaders.setCookieHeader,
        'JSESSIONID=rotated; Path=/jwglxt; HttpOnly',
      );
      req.response.write('ok');
      await req.response.close();
    });
    addTearDown(() => server.close(force: true));

    final seen = <Map<String, String>>[];
    final client = JwxtClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
    )..onCookiesChanged = (cookies) => seen.add(cookies);
    await client.get('/jwglxt/xtgl/index_initMenu.html');
    client.close();

    expect(seen, isNotEmpty);
    expect(seen.last['JSESSIONID'], 'rotated');
  });
}