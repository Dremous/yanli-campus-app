import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// 正方 JWGLXT 登录密码加密：RSA / PKCS#1 v1.5，输出 base64。
String encryptPassword(String password, String modulusB64, String exponentB64) {
  final n = _bigIntFromBase64(modulusB64);
  final e = _bigIntFromBase64(exponentB64);
  if (n.bitLength < 512) {
    throw StateError('RSA modulus 异常，可能是教务系统改版或公钥接口被网关拦截');
  }

  final cipher = PKCS1Encoding(RSAEngine());
  cipher.init(true, PublicKeyParameter<RSAPublicKey>(RSAPublicKey(n, e)));
  final input = Uint8List.fromList(utf8.encode(password));
  final output = cipher.process(input);
  return base64.encode(_stripLeadingZeros(output));
}

BigInt _bigIntFromBase64(String value) {
  final bytes = base64.decode(value.replaceAll(RegExp(r'\s+'), ''));
  var result = BigInt.zero;
  for (final b in bytes) {
    result = (result << 8) | BigInt.from(b);
  }
  return result;
}

List<int> _stripLeadingZeros(Uint8List bytes) {
  var i = 0;
  while (i < bytes.length - 1 && bytes[i] == 0) {
    i++;
  }
  return bytes.sublist(i);
}
