/// AES-256-GCM with a PBKDF2-HMAC-SHA256 derived key (100 000 iterations).
///
/// Wire format (identical to the web version, which used WebCrypto):
/// `salt(16) | iv(12) | ciphertext | tag(16)`.
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

const int _saltLength = 16;
const int _ivLength = 12;
const int _tagBits = 128;
const int _pbkdf2Iterations = 100000;

/// Thrown when decryption fails (wrong password or corrupted data).
class AesDecryptionException implements Exception {
  const AesDecryptionException();
  @override
  String toString() => 'AesDecryptionException: wrong password or corrupted data';
}

Uint8List _randomBytes(int length) {
  final rnd = Random.secure();
  return Uint8List.fromList(List<int>.generate(length, (_) => rnd.nextInt(256)));
}

Uint8List _deriveKey(String password, Uint8List salt) {
  final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
    ..init(Pbkdf2Parameters(salt, _pbkdf2Iterations, 32));
  return derivator.process(Uint8List.fromList(utf8.encode(password)));
}

Uint8List _encryptSync(String text, String password, Uint8List salt, Uint8List iv) {
  final key = _deriveKey(password, salt);
  final cipher = GCMBlockCipher(AESEngine())
    ..init(true, AEADParameters(KeyParameter(key), _tagBits, iv, Uint8List(0)));
  final ct = cipher.process(Uint8List.fromList(utf8.encode(text)));
  final out = Uint8List(_saltLength + _ivLength + ct.length);
  out.setRange(0, _saltLength, salt);
  out.setRange(_saltLength, _saltLength + _ivLength, iv);
  out.setRange(_saltLength + _ivLength, out.length, ct);
  return out;
}

String _decryptSync(Uint8List bytes, String password) {
  if (bytes.length < _saltLength + _ivLength + _tagBits ~/ 8) {
    throw const AesDecryptionException();
  }
  final salt = Uint8List.sublistView(bytes, 0, _saltLength);
  final iv = Uint8List.sublistView(bytes, _saltLength, _saltLength + _ivLength);
  final ct = Uint8List.sublistView(bytes, _saltLength + _ivLength);
  final key = _deriveKey(password, Uint8List.fromList(salt));
  final cipher = GCMBlockCipher(AESEngine())
    ..init(false, AEADParameters(KeyParameter(key), _tagBits, Uint8List.fromList(iv), Uint8List(0)));
  try {
    final pt = cipher.process(Uint8List.fromList(ct));
    return utf8.decode(pt, allowMalformed: true);
  } on InvalidCipherTextException {
    throw const AesDecryptionException();
  } on ArgumentError {
    throw const AesDecryptionException();
  }
}

/// Encrypts [text] with [password]. Key derivation is CPU-heavy, so it runs in
/// a background isolate to keep the UI smooth.
Future<Uint8List> aesEncrypt(String text, String password) {
  final salt = _randomBytes(_saltLength);
  final iv = _randomBytes(_ivLength);
  return Isolate.run(() => _encryptSync(text, password, salt, iv));
}

/// Decrypts data produced by [aesEncrypt] (or by the original web app).
/// Throws [AesDecryptionException] on a wrong password.
Future<String> aesDecrypt(Uint8List bytes, String password) {
  final copy = Uint8List.fromList(bytes);
  return Isolate.run(() => _decryptSync(copy, password));
}

/// Random 32-byte key, e.g. for the on-device history file.
Uint8List randomKey() => _randomBytes(32);

/// Seals [plain] with a raw 256-bit [key]. Output: `iv(12) | ciphertext | tag(16)`.
Uint8List gcmSeal(Uint8List key, Uint8List plain) {
  final iv = _randomBytes(_ivLength);
  final cipher = GCMBlockCipher(AESEngine())
    ..init(true, AEADParameters(KeyParameter(key), _tagBits, iv, Uint8List(0)));
  final ct = cipher.process(plain);
  return Uint8List.fromList([...iv, ...ct]);
}

/// Opens data produced by [gcmSeal]. Throws [AesDecryptionException] on failure.
Uint8List gcmOpen(Uint8List key, Uint8List data) {
  if (data.length < _ivLength + _tagBits ~/ 8) throw const AesDecryptionException();
  final iv = Uint8List.fromList(data.sublist(0, _ivLength));
  final cipher = GCMBlockCipher(AESEngine())
    ..init(false, AEADParameters(KeyParameter(key), _tagBits, iv, Uint8List(0)));
  try {
    return cipher.process(Uint8List.fromList(data.sublist(_ivLength)));
  } on InvalidCipherTextException {
    throw const AesDecryptionException();
  }
}
