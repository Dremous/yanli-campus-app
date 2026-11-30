class JwxtException implements Exception {
  JwxtException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}
