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
    LocalCipher.resetStorageOverridesForTesting();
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

  test('读取主密钥失败时不会生成新密钥覆盖原密钥，恢复后可重试', () async {
    final originalKey = base64Encode(List<int>.generate(32, (i) => i));
    FlutterSecureStorage.setMockInitialValues({
      'jwxt_local_master_key_v1': originalKey,
    });
    LocalCipher.resetKeyCacheForTesting();
    var writes = 0;
    LocalCipher.writeKeyOverrideForTesting = (_, __) async {
      writes++;
    };
    LocalCipher.readKeyOverrideForTesting = (_) async {
      throw StateError('keychain busy');
    };

    await expectLater(
      LocalCipher.encryptString('密文', aad: 'cache:grades:u'),
      throwsA(isA<LocalCipherUnavailable>()),
    );
    expect(writes, 0);
    expect(
      await secureStorage.read(key: 'jwxt_local_master_key_v1'),
      originalKey,
    );

    LocalCipher.readKeyOverrideForTesting = null;
    final payload = await LocalCipher.encryptString('恢复后', aad: 'cache:grades:u');
    expect(
      await LocalCipher.decryptString(payload, aad: 'cache:grades:u'),
      '恢复后',
    );
  });

  test('已保存主密钥格式异常时不会覆盖原值', () async {
    FlutterSecureStorage.setMockInitialValues({
      'jwxt_local_master_key_v1': 'broken-key',
    });
    LocalCipher.resetKeyCacheForTesting();

    await expectLater(
      LocalCipher.encryptString('密文', aad: 'cache:schedule:u'),
      throwsA(isA<LocalCipherUnavailable>()),
    );
    expect(
      await secureStorage.read(key: 'jwxt_local_master_key_v1'),
      'broken-key',
    );
  });
}
