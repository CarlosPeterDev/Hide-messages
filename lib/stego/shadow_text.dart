/// ShadowText zero-width steganography engine.
///
/// A faithful port of the encoder/decoder from the original web app, so the
/// output of one can be read by the other.
///
/// Payload layout: `flags(1) | data...`
///  * flag `0x01` – data was compressed with LZString (UTF-16 flavour)
///  * flag `0x02` – data is AES-256-GCM encrypted (see `aes.dart`)
///
/// Every payload byte is written as 8 zero-width characters (`U+200B` = 0,
/// `U+200C` = 1), bytes are separated by `U+200D`, and the whole run starts
/// with the marker `U+FEFF`.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'aes.dart';
import 'lzstring.dart';

/// Bit `0`.
const String zw0 = '\u200B';

/// Bit `1`.
const String zw1 = '\u200C';

/// Byte delimiter.
const String zwDelimiter = '\u200D';

/// Start-of-payload marker.
const String zwStart = '\uFEFF';

const int _zw0Code = 0x200B;
const int _zw1Code = 0x200C;
const int _zwdCode = 0x200D;
const int _zwsCode = 0xFEFF;

const int flagCompressed = 0x01;
const int flagEncrypted = 0x02;

bool isZeroWidthRune(int rune) =>
    rune == _zw0Code || rune == _zw1Code || rune == _zwdCode || rune == _zwsCode;

/// Why a decode attempt could not reveal the hidden message.
enum DecodeError { passwordRequired, wrongPassword, decodeFailed }

class DecodeResult {
  const DecodeResult({
    required this.visible,
    this.hidden,
    this.error,
    this.count = 0,
    this.isEncrypted = false,
    this.isCompressed = false,
  });

  /// The text with every invisible character stripped out.
  final String visible;

  /// The revealed secret, or `null` when nothing could be extracted.
  final String? hidden;
  final DecodeError? error;

  /// Number of zero-width characters found in the input.
  final int count;
  final bool isEncrypted;
  final bool isCompressed;
}

// -----------------------------------------------------------------------------
// Byte <-> zero-width
// -----------------------------------------------------------------------------

String bytesToZw(Uint8List bytes) {
  final sb = StringBuffer(zwStart);
  for (var i = 0; i < bytes.length; i++) {
    final b = bytes[i];
    for (var bit = 7; bit >= 0; bit--) {
      sb.write(((b >> bit) & 1) == 1 ? zw1 : zw0);
    }
    if (i < bytes.length - 1) sb.write(zwDelimiter);
  }
  return sb.toString();
}

Uint8List? zwToBytes(String zw) {
  if (!zw.startsWith(zwStart)) return null;
  final groups = zw.substring(1).split(zwDelimiter);
  final bytes = Uint8List(groups.length);
  for (var i = 0; i < groups.length; i++) {
    var byte = 0;
    var bit = 7;
    for (final unit in groups[i].codeUnits) {
      if (unit == _zw1Code && bit >= 0) byte |= 1 << bit;
      bit--;
    }
    bytes[i] = byte;
  }
  return bytes;
}

/// Hides [zwPayload] inside [visible]: right after the first character, or
/// spread evenly through the whole text when [scatter] is set.
String injectZw(String visible, String zwPayload, bool scatter) {
  if (visible.isEmpty) return zwPayload;
  final visChars = visible.runes.toList();
  if (!scatter) {
    return String.fromCharCode(visChars.first) +
        zwPayload +
        String.fromCharCodes(visChars.sublist(1));
  }

  final zwChars = zwPayload.runes.toList();
  final n = visChars.length;
  final p = zwChars.length;
  final out = StringBuffer();
  var zwIdx = 0;
  for (var i = 0; i < n; i++) {
    final target = ((i / n) * p).round();
    while (zwIdx < target && zwIdx < p) {
      out.writeCharCode(zwChars[zwIdx++]);
    }
    out.writeCharCode(visChars[i]);
  }
  while (zwIdx < p) {
    out.writeCharCode(zwChars[zwIdx++]);
  }
  return out.toString();
}

// -----------------------------------------------------------------------------
// High level API
// -----------------------------------------------------------------------------

Future<String> encodeMessage({
  required String visible,
  required String hidden,
  String password = '',
  bool compress = false,
  bool scatter = false,
}) async {
  var flags = 0;
  var text = hidden;

  if (compress) {
    text = LZString.compressToUTF16(text);
    flags |= flagCompressed;
  }

  final Uint8List dataBytes;
  if (password.isNotEmpty) {
    dataBytes = await aesEncrypt(text, password);
    flags |= flagEncrypted;
  } else {
    dataBytes = Uint8List.fromList(utf8.encode(text));
  }

  final payload = Uint8List(1 + dataBytes.length)
    ..[0] = flags
    ..setRange(1, 1 + dataBytes.length, dataBytes);

  return injectZw(visible, bytesToZw(payload), scatter);
}

Future<DecodeResult> decodeMessage(String encoded, {String password = ''}) async {
  final visibleOnly = StringBuffer();
  final zwOnly = StringBuffer();
  var invisibleCount = 0;
  for (final rune in encoded.runes) {
    if (isZeroWidthRune(rune)) {
      zwOnly.writeCharCode(rune);
      invisibleCount++;
    } else {
      visibleOnly.writeCharCode(rune);
    }
  }
  final visible = visibleOnly.toString();

  final bytes = zwToBytes(zwOnly.toString());
  if (bytes == null || bytes.isEmpty) {
    return DecodeResult(visible: visible);
  }

  final flags = bytes[0];
  final dataBytes = Uint8List.sublistView(bytes, 1);
  final isCompressed = (flags & flagCompressed) != 0;
  final isEncrypted = (flags & flagEncrypted) != 0;

  DecodeResult failure(DecodeError error) => DecodeResult(
        visible: visible,
        error: error,
        count: invisibleCount,
        isEncrypted: isEncrypted,
        isCompressed: isCompressed,
      );

  try {
    final String? hidden;
    if (isEncrypted) {
      if (password.isEmpty) return failure(DecodeError.passwordRequired);
      final decrypted = await aesDecrypt(dataBytes, password);
      hidden = isCompressed ? LZString.decompressFromUTF16(decrypted) : decrypted;
    } else {
      final text = utf8.decode(dataBytes, allowMalformed: true);
      hidden = isCompressed ? LZString.decompressFromUTF16(text) : text;
    }
    return DecodeResult(
      visible: visible,
      hidden: hidden,
      count: invisibleCount,
      isEncrypted: isEncrypted,
      isCompressed: isCompressed,
    );
  } catch (_) {
    return failure(isEncrypted ? DecodeError.wrongPassword : DecodeError.decodeFailed);
  }
}
