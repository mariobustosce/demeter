import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Par PKCE (RFC 7636, método S256) del login con TikTok.
class Pkce {
  Pkce._(this.verifier) : challenge = challengeOf(verifier);

  /// 64 bytes aleatorios → 86 caracteres base64url, dentro de 43..128.
  factory Pkce.generate([Random? random]) {
    final rnd = random ?? Random.secure();
    final bytes = List<int>.generate(64, (_) => rnd.nextInt(256));
    return Pkce._(_base64Url(bytes));
  }

  final String verifier;
  final String challenge;

  /// base64url(sha256(verifier)) sin relleno.
  static String challengeOf(String verifier) =>
      _base64Url(sha256.convert(ascii.encode(verifier)).bytes);

  static String _base64Url(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');
}
