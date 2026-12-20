/// Dart port of the `compressToUTF16` / `decompressFromUTF16` pair from
/// lz-string 1.5.0 (https://github.com/pieroxy/lz-string, MIT).
///
/// The output is bit-for-bit identical to the JavaScript library, which is what
/// the original ShadowText web app used, so messages compressed on the web can
/// be decoded here and vice-versa.
library;

class LZString {
  LZString._();

  /// Compresses [input] to a string whose UTF-16 code units are all in
  /// `0x20..0x801F` (15 bits per unit, shifted by 32) plus a trailing space.
  static String compressToUTF16(String input) {
    return '${_compress(input, 15, (a) => a + 32)} ';
  }

  /// Reverses [compressToUTF16]. Returns `null` for malformed / empty input.
  static String? decompressFromUTF16(String compressed) {
    if (compressed.isEmpty) return null;
    return _decompress(
      compressed.length,
      16384,
      (index) => index < compressed.length ? compressed.codeUnitAt(index) - 32 : 0,
    );
  }

  // ---------------------------------------------------------------------------
  // Compression
  // ---------------------------------------------------------------------------

  static String _compress(String uncompressed, int bitsPerChar, int Function(int) getChar) {
    final dictionary = <String, int>{};
    final dictionaryToCreate = <String>{};
    var w = '';
    var enlargeIn = 2; // compensate for the first entry which should not count
    var dictSize = 3;
    var numBits = 2;
    final data = <int>[];
    var dataVal = 0;
    var dataPosition = 0;

    void writeBit(int bit) {
      dataVal = (dataVal << 1) | bit;
      if (dataPosition == bitsPerChar - 1) {
        dataPosition = 0;
        data.add(getChar(dataVal));
        dataVal = 0;
      } else {
        dataPosition++;
      }
    }

    // Writes [count] bits of [value], least-significant bit first.
    void writeBits(int value, int count) {
      for (var i = 0; i < count; i++) {
        writeBit(value & 1);
        value >>= 1;
      }
    }

    void bumpEnlarge() {
      enlargeIn--;
      if (enlargeIn == 0) {
        enlargeIn = 1 << numBits;
        numBits++;
      }
    }

    void emitNewChar(String ch) {
      final code = ch.codeUnitAt(0);
      if (code < 256) {
        writeBits(0, numBits);
        writeBits(code, 8);
      } else {
        writeBits(1, numBits);
        writeBits(code, 16);
      }
    }

    for (var ii = 0; ii < uncompressed.length; ii++) {
      final c = uncompressed[ii];
      if (!dictionary.containsKey(c)) {
        dictionary[c] = dictSize++;
        dictionaryToCreate.add(c);
      }

      final wc = w + c;
      if (dictionary.containsKey(wc)) {
        w = wc;
      } else {
        if (dictionaryToCreate.contains(w)) {
          emitNewChar(w);
          bumpEnlarge();
          dictionaryToCreate.remove(w);
        } else {
          writeBits(dictionary[w]!, numBits);
        }
        bumpEnlarge();
        // Add wc to the dictionary.
        dictionary[wc] = dictSize++;
        w = c;
      }
    }

    // Output the code for w.
    if (w.isNotEmpty) {
      if (dictionaryToCreate.contains(w)) {
        emitNewChar(w);
        bumpEnlarge();
        dictionaryToCreate.remove(w);
      } else {
        writeBits(dictionary[w]!, numBits);
      }
      bumpEnlarge();
    }

    // Mark the end of the stream.
    writeBits(2, numBits);

    // Flush the last char.
    while (true) {
      dataVal = dataVal << 1;
      if (dataPosition == bitsPerChar - 1) {
        data.add(getChar(dataVal));
        break;
      } else {
        dataPosition++;
      }
    }
    return String.fromCharCodes(data);
  }

  // ---------------------------------------------------------------------------
  // Decompression
  // ---------------------------------------------------------------------------

  static String? _decompress(int length, int resetValue, int Function(int) getNextValue) {
    final dictionary = <int, String>{};
    var enlargeIn = 4;
    var dictSize = 4;
    var numBits = 3;
    final result = StringBuffer();

    var dataVal = getNextValue(0);
    var dataPosition = resetValue;
    var dataIndex = 1;

    int readBits(int count) {
      var bits = 0;
      final maxPower = 1 << count;
      var power = 1;
      while (power != maxPower) {
        final resb = dataVal & dataPosition;
        dataPosition >>= 1;
        if (dataPosition == 0) {
          dataPosition = resetValue;
          dataVal = getNextValue(dataIndex++);
        }
        bits |= (resb > 0 ? 1 : 0) * power;
        power <<= 1;
      }
      return bits;
    }

    String c;
    switch (readBits(2)) {
      case 0:
        c = String.fromCharCode(readBits(8));
      case 1:
        c = String.fromCharCode(readBits(16));
      case 2:
        return '';
      default:
        return null;
    }
    dictionary[3] = c;
    var w = c;
    result.write(c);

    while (true) {
      if (dataIndex > length) return '';

      var code = readBits(numBits);
      switch (code) {
        case 0:
          dictionary[dictSize++] = String.fromCharCode(readBits(8));
          code = dictSize - 1;
          enlargeIn--;
        case 1:
          dictionary[dictSize++] = String.fromCharCode(readBits(16));
          code = dictSize - 1;
          enlargeIn--;
        case 2:
          return result.toString();
      }

      if (enlargeIn == 0) {
        enlargeIn = 1 << numBits;
        numBits++;
      }

      String entry;
      final known = dictionary[code];
      if (known != null) {
        entry = known;
      } else if (code == dictSize) {
        entry = w + w[0];
      } else {
        return null;
      }
      result.write(entry);

      // Add w + entry[0] to the dictionary.
      dictionary[dictSize++] = w + entry[0];
      enlargeIn--;

      w = entry;

      if (enlargeIn == 0) {
        enlargeIn = 1 << numBits;
        numBits++;
      }
    }
  }
}
