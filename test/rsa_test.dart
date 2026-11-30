import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/jwxt/rsa.dart';

void main() {
  test('RSA PKCS#1 v1.5 输出与 1024 位模长一致', () {
    const modulus =
        'AKpWcnGEtwm1LN4gOl5tC1suOD1n1REPs0xsnTY9UKqvkMwJ/XNcyq+6mumAonJBoy+d7hE6jG/9PLOJngF41srFA693wBJpJeGO+GXNX0V0BgaJ6yME24W9KHQED6T9HmNC5DAPqO01jHzV5gb08RnbcNSdvhQfOJthLJQXFtcV';
    const exponent = 'AQAB';
    final out = encryptPassword('test123', modulus, exponent);
    expect(RegExp(r'^[A-Za-z0-9+/]+=*$').hasMatch(out), isTrue);
    expect(base64.decode(out).length, 128);
  });
}
