// Compatibility tests against golden vectors produced by the ORIGINAL web
// implementation (see tool/gen_vectors.cjs). They prove that this app and the
// old HTML version read and write exactly the same format.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadowtext/stego/lzstring.dart';
import 'package:shadowtext/stego/shadow_text.dart';

void main() {
  final vectors = jsonDecode(File('test/vectors.json').readAsStringSync()) as Map<String, dynamic>;
  final cases = (vectors['cases'] as List).cast<Map<String, dynamic>>();
  final lz = (vectors['lz'] as List).cast<Map<String, dynamic>>();

  group('LZString (UTF-16) matches lz-string 1.5.0', () {
    for (final v in lz) {
      final input = v['input'] as String;
      final expected = v['utf16'] as String;
      final label = input.length > 24 ? '${input.substring(0, 24)}…' : input;

      test('compress "$label"', () {
        expect(LZString.compressToUTF16(input), expected);
      });

      test('round-trip "$label"', () {
        final back = LZString.decompressFromUTF16(expected);
        // lz-string returns null for the empty-string input case.
        expect(back ?? '', input);
      });
    }
  });

  group('Decode what the web app produced', () {
    for (final c in cases) {
      test(c['name'] as String, () async {
        final result = await decodeMessage(
          c['encoded'] as String,
          password: c['password'] as String,
        );
        expect(result.error, isNull);
        expect(result.hidden, c['hidden']);
        expect(result.visible, c['visible']);
        expect(result.isEncrypted, (c['password'] as String).isNotEmpty);
        expect(result.isCompressed, c['compress']);
      });
    }

    test('wrong password is reported', () async {
      final c = cases.firstWhere((c) => c['name'] == 'aes');
      final result = await decodeMessage(c['encoded'] as String, password: 'definitely-wrong');
      expect(result.hidden, isNull);
      expect(result.error, DecodeError.wrongPassword);
    });

    test('missing password is reported', () async {
      final c = cases.firstWhere((c) => c['name'] == 'aes');
      final result = await decodeMessage(c['encoded'] as String);
      expect(result.error, DecodeError.passwordRequired);
      expect(result.visible, c['visible']);
    });
  });

  group('Encode produces the same bytes as the web app', () {
    for (final c in cases.where((c) => c['deterministic'] == true)) {
      test(c['name'] as String, () async {
        final encoded = await encodeMessage(
          visible: c['visible'] as String,
          hidden: c['hidden'] as String,
          password: c['password'] as String,
          compress: c['compress'] as bool,
          scatter: c['scatter'] as bool,
        );
        expect(encoded, c['encoded']);
      });
    }
  });

  group('Round trips', () {
    final combos = <({bool compress, bool scatter, String password})>[
      for (final compress in [false, true])
        for (final scatter in [false, true])
          for (final password in ['', 'pässword🔑']) (compress: compress, scatter: scatter, password: password),
    ];

    for (final k in combos) {
      test('compress=${k.compress} scatter=${k.scatter} aes=${k.password.isNotEmpty}', () async {
        const visible = 'Hello 😀 world, nothing to see here.';
        const hidden = 'مرحبا 🌟 秘密 — the eagle lands at 21:00';
        final encoded = await encodeMessage(
          visible: visible,
          hidden: hidden,
          password: k.password,
          compress: k.compress,
          scatter: k.scatter,
        );
        final result = await decodeMessage(encoded, password: k.password);
        expect(result.error, isNull);
        expect(result.hidden, hidden);
        expect(result.visible, visible);
      });
    }

    test('an emoji as the first character is never split', () async {
      final encoded = await encodeMessage(visible: '😀 hi', hidden: 'x');
      expect(encoded.startsWith('😀'), isTrue);
      final result = await decodeMessage(encoded);
      expect(result.visible, '😀 hi');
      expect(result.hidden, 'x');
    });

    test('plain text reports no hidden message', () async {
      final result = await decodeMessage('just a normal sentence');
      expect(result.hidden, isNull);
      expect(result.error, isNull);
      expect(result.count, 0);
    });
  });

  group('Compact (variation selector) method', () {
    for (final compress in [false, true]) {
      for (final scatter in [false, true]) {
        for (final password in ['', 'secret🔑']) {
          test('compress=$compress scatter=$scatter aes=${password.isNotEmpty}', () async {
            const visible = 'Meet me at the usual place, 9pm.';
            const hidden = 'مرحبا 🌟 the eagle has landed 秘密';
            final encoded = await encodeMessage(
              visible: visible,
              hidden: hidden,
              password: password,
              compress: compress,
              scatter: scatter,
              method: HideMethod.variation,
            );
            // Far shorter than the zero-width encoding of the same secret.
            final zw = await encodeMessage(visible: visible, hidden: hidden, password: password, compress: compress, scatter: scatter);
            expect(encoded.runes.length, lessThan(zw.runes.length));
            final result = await decodeMessage(encoded, password: password);
            expect(result.error, isNull);
            expect(result.hidden, hidden);
            expect(result.visible, visible);
          });
        }
      }
    }

    test('ordinary emoji selectors are not mistaken for a message', () async {
      final result = await decodeMessage('I \u2764\uFE0F you \u263A\uFE0F');
      expect(result.hidden, isNull);
      expect(result.error, isNull);
      expect(result.count, 0);
    });
  });

  group('Damage detection', () {
    test('some zero-width characters removed -> damaged, not "wrong password"', () async {
      final encoded = await encodeMessage(visible: 'Hello there', hidden: 'secret', password: 'pw');
      final runes = encoded.runes.toList();
      // Drop a handful of invisible characters from the middle.
      var removed = 0;
      final damaged = String.fromCharCodes(runes.where((r) {
        if (isZeroWidthRune(r) && removed < 5 && r == 0x200B) {
          removed++;
          return false;
        }
        return true;
      }));
      final result = await decodeMessage(damaged, password: 'pw');
      expect(result.error, DecodeError.damaged);
    });

    test('start marker removed -> damaged', () async {
      final encoded = await encodeMessage(visible: 'Hello there', hidden: 'secret');
      final result = await decodeMessage(encoded.replaceAll('\uFEFF', ''));
      expect(result.error, DecodeError.damaged);
    });

    test('emoji joiners alone are not reported as damage', () async {
      final result = await decodeMessage('family: \u{1F468}\u200D\u{1F469}\u200D\u{1F467}');
      expect(result.error, isNull);
      expect(result.hidden, isNull);
    });
  });
}
