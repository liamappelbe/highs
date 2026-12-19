// Copyright 2026 The Dart package:highs authors
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     https://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'dart:ffi' as ffi;

import 'package:ffi/ffi.dart';
import 'package:highs/highs.dart';
import 'package:highs/src/util.dart';
import 'package:test/test.dart';

void _expectEnumRoundTrip<T extends Enum>(
  List<T> values,
  int Function(T) getValue,
  T Function(int) fromValue,
) {
  for (final e in values) {
    expect(fromValue(getValue(e)), equals(e));
  }
  expect(() => fromValue(9999), throwsArgumentError);
  expect(() => fromValue(-9999), throwsArgumentError);
}

void main() {
  group('HighsException', () {
    test('toString includes message and status', () {
      final ex = HighsException(kHighsStatusError, 'solve failed');
      expect(ex.status, equals(kHighsStatusError));
      expect(ex.message, equals('solve failed'));
      expect(ex.toString(), contains('HighsException'));
      expect(ex.toString(), contains('solve failed'));
      expect(ex.toString(), contains('$kHighsStatusError'));
    });
  });

  group('checkStatus', () {
    test('allows kHighsStatusOk and kHighsStatusWarning', () {
      expect(() => checkStatus(kHighsStatusOk, 'Highs_run'), returnsNormally);
      expect(
        () => checkStatus(kHighsStatusWarning, 'Highs_run'),
        returnsNormally,
      );
    });

    test('throws HighsException on error or unknown status', () {
      expect(
        () => checkStatus(kHighsStatusError, 'Highs_run'),
        throwsA(
          isA<HighsException>()
              .having((e) => e.status, 'status', kHighsStatusError)
              .having((e) => e.message, 'message', contains('Highs_run')),
        ),
      );
      expect(
        () => checkStatus(42, 'Highs_run'),
        throwsA(
          isA<HighsException>()
              .having((e) => e.status, 'status', 42)
              .having((e) => e.message, 'message', contains('Highs_run')),
        ),
      );
    });
  });

  group('checkInt32', () {
    test('accepts 32-bit signed int boundaries', () {
      expect(() => checkInt32(0), returnsNormally);
      expect(() => checkInt32(-0x80000000), returnsNormally);
      expect(() => checkInt32(0x7fffffff), returnsNormally);
    });

    test('throws RangeError outside signed 32-bit range', () {
      expect(() => checkInt32(-0x80000001, 'v'), throwsRangeError);
      expect(() => checkInt32(0x80000000, 'v'), throwsRangeError);
    });
  });

  group('toNativeCString', () {
    test('encodes ASCII and multi-byte UTF-8 strings', () {
      using((arena) {
        final ascii = toNativeCString(arena, 'hello', maxBytes: 5);
        expect(ascii.cast<Utf8>().toDartString(), equals('hello'));

        // 'é' is 2 UTF-8 bytes; '€' is 3 UTF-8 bytes (total 5 bytes).
        final utf8Str = toNativeCString(arena, 'é€', maxBytes: 5);
        expect(utf8Str.cast<Utf8>().toDartString(), equals('é€'));
      });
    });

    test('rejects embedded NUL characters', () {
      using((arena) {
        expect(
          () => toNativeCString(arena, 'abc\u0000def', name: 's'),
          throwsArgumentError,
        );
      });
    });

    test('rejects strings exceeding maxBytes in UTF-8', () {
      using((arena) {
        expect(
          () => toNativeCString(arena, 'abcdef', name: 's', maxBytes: 5),
          throwsArgumentError,
        );
        // 2 code units, 6 UTF-8 bytes > 5.
        expect(
          () => toNativeCString(arena, '€€', name: 's', maxBytes: 5),
          throwsArgumentError,
        );
      });
    });
  });

  group('Enums', () {
    test('HighsModelStatus round-trips and rejects invalid values', () {
      expect(HighsModelStatus.values, hasLength(20));
      expect(HighsModelStatus.notSet.value, equals(kHighsModelStatusNotset));
      _expectEnumRoundTrip(
        HighsModelStatus.values,
        (e) => e.value,
        HighsModelStatus.fromValue,
      );
    });

    test('HighsSolutionStatus round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        HighsSolutionStatus.values,
        (e) => e.value,
        HighsSolutionStatus.fromValue,
      );
    });
  });

  group('checkLength', () {
    test('returns normally when length matches', () {
      expect(() => checkLength(0, 0, 'empty'), returnsNormally);
      expect(() => checkLength(3, 3, 'colCost'), returnsNormally);
    });

    test('throws ArgumentError when length mismatches', () {
      expect(
        () => checkLength(2, 5, 'colCost'),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'colCost')
              .having((e) => e.invalidValue, 'invalidValue', 2)
              .having(
                (e) => e.message.toString(),
                'message',
                allOf(contains('2'), contains('5')),
              ),
        ),
      );
    });
  });

  group('copyDoubleList and copyIntList', () {
    test('return nullptr for empty lists', () {
      using((arena) {
        expect(copyDoubleList(arena, []), equals(ffi.nullptr));
        expect(copyIntList(arena, []), equals(ffi.nullptr));
      });
    });

    test('allocate and copy values accurately', () {
      using((arena) {
        final doublePtr = copyDoubleList(arena, [1.5, -2.5, 0.0, 3.25]);
        expect(doublePtr, isNot(equals(ffi.nullptr)));
        expect(doublePtr[0], equals(1.5));
        expect(doublePtr[1], equals(-2.5));
        expect(doublePtr[2], equals(0.0));
        expect(doublePtr[3], equals(3.25));

        final intPtr = copyIntList(arena, [10, -20, 0, 30]);
        expect(intPtr, isNot(equals(ffi.nullptr)));
        expect(intPtr[0], equals(10));
        expect(intPtr[1], equals(-20));
        expect(intPtr[2], equals(0));
        expect(intPtr[3], equals(30));
      });
    });

    test('copyIntList rejects values outside 32-bit int range', () {
      using((arena) {
        expect(() => copyIntList(arena, [0x80000000]), throwsRangeError);
        expect(() => copyIntList(arena, [-0x80000001]), throwsRangeError);
      });
    });
  });
}
