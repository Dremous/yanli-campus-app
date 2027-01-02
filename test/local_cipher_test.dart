import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/core/local_cipher.dart';
import 'package:yanli_campus/core/secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    LocalCipher.resetKeyCacheForTesting();
  });

  test('首次并发加密只初始化一把主密钥，所有密文均可解密', () async {
    final plaintexts = List.generate(12, (i) => '明文-$i');
    final payloads = await Future.wait([
      for (var i = 0; i < plaintexts.length; i++)
        LocalCipher.encryptString(
          plaintexts[i],
          aad: 'cache:grades:user-$i',
        ),
    ]);

    final stored = await secureStorage.read(key: 'jwxt_local_master_key_v1');
    expect(stored, isNotNull);
    expect(base64Decode(stored!).length, 32);

    for (var i = 0; i < payloads.length; i++) {
      expect(
        await LocalCipher.decryptString(
          payloads[i],
          aad: 'cache:grades:user-$i',
        ),
        plaintexts[i],
      );
    }
  });

  test('安全存储未保留密钥时同一会话仍复用内存密钥', () async {
    final first = await LocalCipher.encryptString('第一份', aad: 'cache:schedule:u');
    // 模拟 Linux 无密钥环：写入返回成功但实际没有落盘。
    FlutterSecureStorage.setMockInitialValues({});
    final second = await LocalCipher.encryptString('第二份', aad: 'cache:schedule:u');

    expect(
      await LocalCipher.decryptString(first, aad: 'cache:schedule:u'),
      '第一份',
    );
    expect(
      await LocalCipher.decryptString(second, aad: 'cache:schedule:u'),
      '第二份',
    );
  });
}
