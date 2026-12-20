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

    test('handles empty strings according to allowEmpty', () {
      using((arena) {
        final empty = toNativeCString(arena, '');
        expect(empty.cast<Utf8>().toDartString(), equals(''));
        expect(
          () => toNativeCString(arena, '', name: 's', allowEmpty: false),
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 's')),
        );
      });
    });
  });

  group('withNativeString, readNativeName, and lookupIndexByName', () {
    test('withNativeString marshals string and checks status', () {
      String? captured;
      withNativeString(
        'model.lp',
        (ptr) {
          captured = ptr.cast<Utf8>().toDartString();
          return kHighsStatusOk;
        },
        'Highs_readModel',
        name: 'filename',
        allowEmpty: false,
      );
      expect(captured, equals('model.lp'));

      expect(
        () => withNativeString(
          '',
          (_) => kHighsStatusOk,
          'Highs_readModel',
          name: 'filename',
          allowEmpty: false,
        ),
        throwsArgumentError,
      );
      expect(
        () => withNativeString(
          'bad\u0000name',
          (_) => kHighsStatusOk,
          'Highs_readModel',
          name: 'path',
        ),
        throwsArgumentError,
      );
      expect(
        () => withNativeString(
          'abcdef',
          (_) => kHighsStatusOk,
          'Highs_passColName',
          name: 'name',
          maxBytes: 5,
        ),
        throwsArgumentError,
      );
      expect(
        () => withNativeString(
          'model.lp',
          (_) => kHighsStatusError,
          'Highs_readModel',
        ),
        throwsA(isA<HighsException>()),
      );
    });

    test('readNativeName returns string, null on error/empty, or throws', () {
      final ok = readNativeName((buf) {
        final bytes = buf.cast<ffi.Uint8>();
        bytes[0] = 0x78; // 'x'
        bytes[1] = 0x30; // '0'
        bytes[2] = 0;
        return kHighsStatusOk;
      }, 'Highs_getColName');
      expect(ok, equals('x0'));

      final empty = readNativeName((buf) {
        buf.cast<ffi.Uint8>()[0] = 0;
        return kHighsStatusOk;
      }, 'Highs_getColName');
      expect(empty, isNull);

      final err = readNativeName((_) => kHighsStatusError, 'Highs_getColName');
      expect(err, isNull);

      expect(
        () => readNativeName((_) => 99, 'Highs_getColName'),
        throwsA(isA<HighsException>()),
      );
    });

    test('lookupIndexByName returns index, null on empty/error, or throws', () {
      var called = false;
      expect(
        lookupIndexByName('', (_, _) {
          called = true;
          return kHighsStatusOk;
        }, 'Highs_getColByName'),
        isNull,
      );
      expect(called, isFalse);

      expect(
        () => lookupIndexByName(
          'x\u0000y',
          (_, _) => kHighsStatusOk,
          'Highs_getColByName',
        ),
        throwsArgumentError,
      );

      final found = lookupIndexByName('x1', (namePtr, outPtr) {
        expect(namePtr.cast<Utf8>().toDartString(), equals('x1'));
        outPtr.value = 3;
        return kHighsStatusOk;
      }, 'Highs_getColByName');
      expect(found, equals(3));

      final notFound = lookupIndexByName(
        'missing',
        (_, _) => kHighsStatusError,
        'Highs_getColByName',
      );
      expect(notFound, isNull);

      expect(
        () => lookupIndexByName('x1', (_, _) => 99, 'Highs_getColByName'),
        throwsA(isA<HighsException>()),
      );
    });
  });

  group('Enums', () {
    test('ModelStatus round-trips and rejects invalid values', () {
      expect(ModelStatus.values, hasLength(20));
      expect(ModelStatus.notSet.value, equals(kHighsModelStatusNotset));
      _expectEnumRoundTrip(
        ModelStatus.values,
        (e) => e.value,
        ModelStatus.fromValue,
      );
    });

    test('ObjectiveSense round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        ObjectiveSense.values,
        (e) => e.value,
        ObjectiveSense.fromValue,
      );
    });

    test('VariableType round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        VariableType.values,
        (e) => e.value,
        VariableType.fromValue,
      );
    });

    test('SolutionStatus round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        SolutionStatus.values,
        (e) => e.value,
        SolutionStatus.fromValue,
      );
    });

    test('BasisStatus round-trips and rejects invalid values', () {
      expect(BasisStatus.values, hasLength(5));
      expect(BasisStatus.lower.value, equals(kHighsBasisStatusLower));
      _expectEnumRoundTrip(
        BasisStatus.values,
        (e) => e.value,
        BasisStatus.fromValue,
      );
    });

    test('IisBoundStatus round-trips and rejects invalid values', () {
      expect(IisBoundStatus.values, hasLength(4));
      expect(IisBoundStatus.free.value, equals(kHighsIisBoundFree));
      expect(IisBoundStatus.boxed.value, equals(kHighsIisBoundBoxed));
      _expectEnumRoundTrip(
        IisBoundStatus.values,
        (e) => e.value,
        IisBoundStatus.fromValue,
      );
    });

    test('IisStatus round-trips and rejects invalid values', () {
      expect(IisStatus.values, hasLength(3));
      expect(
        IisStatus.notInConflict.value,
        equals(kHighsIisStatusNotInConflict),
      );
      expect(IisStatus.inConflict.value, equals(kHighsIisStatusInConflict));
      _expectEnumRoundTrip(
        IisStatus.values,
        (e) => e.value,
        IisStatus.fromValue,
      );
    });

    test('HessianFormat matches HiGHS constants', () {
      expect(HessianFormat.values, hasLength(2));
      expect(
        HessianFormat.triangular.value,
        equals(kHighsHessianFormatTriangular),
      );
      expect(HessianFormat.square.value, equals(kHighsHessianFormatSquare));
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

  group('NaN and finiteness checks', () {
    test('checkNotNaN accepts finite and infinite values, rejects NaN', () {
      expect(() => checkNotNaN(0.0, 'v'), returnsNormally);
      expect(() => checkNotNaN(double.infinity, 'v'), returnsNormally);
      expect(() => checkNotNaN(double.negativeInfinity, 'v'), returnsNormally);
      expect(
        () => checkNotNaN(double.nan, 'lower'),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'lower')),
      );
    });

    test('checkNoNaN accepts lists without NaN, rejects lists with NaN', () {
      expect(
        () => checkNoNaN([0.0, double.infinity, -double.infinity], 'bounds'),
        returnsNormally,
      );
      expect(
        () => checkNoNaN([1.0, double.nan, 2.0], 'bounds'),
        throwsA(
          isA<ArgumentError>().having((e) => e.name, 'name', 'bounds[1]'),
        ),
      );
    });

    test('checkFinite accepts finite values, rejects NaN and infinities', () {
      expect(() => checkFinite(0.0, 'v'), returnsNormally);
      expect(() => checkFinite(-42.5, 'v'), returnsNormally);
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => checkFinite(bad, 'offset'),
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'offset')),
        );
      }
    });

    test('checkFiniteList accepts finite lists, rejects non-finite items', () {
      expect(
        () => checkFiniteList([-1.5, 0.0, 2.5], 'values'),
        returnsNormally,
      );
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => checkFiniteList([1.0, bad], 'values'),
          throwsA(
            isA<ArgumentError>().having((e) => e.name, 'name', 'values[1]'),
          ),
        );
      }
    });

    test(
      'checkPenalty accepts finite and -infinity, rejects NaN and +infinity',
      () {
        expect(() => checkPenalty(-double.infinity, 'p'), returnsNormally);
        expect(() => checkPenalty(-1.0, 'p'), returnsNormally);
        expect(() => checkPenalty(0.0, 'p'), returnsNormally);
        expect(() => checkPenalty(2.5, 'p'), returnsNormally);
        for (final bad in [double.nan, double.infinity]) {
          expect(
            () => checkPenalty(bad, 'penalty'),
            throwsA(
              isA<ArgumentError>().having((e) => e.name, 'name', 'penalty'),
            ),
          );
        }
      },
    );

    test(
      'checkPenaltyList accepts valid lists, rejects NaN or +infinity items',
      () {
        expect(
          () => checkPenaltyList([-double.infinity, -1.0, 0.0, 3.0], 'pen'),
          returnsNormally,
        );
        for (final bad in [double.nan, double.infinity]) {
          expect(
            () => checkPenaltyList([1.0, bad], 'pen'),
            throwsA(
              isA<ArgumentError>().having((e) => e.name, 'name', 'pen[1]'),
            ),
          );
        }
      },
    );
  });

  group('copyDoubleList, allocDoubleList, copyIntList, copyEnumList, '
      'allocIntList, and readEnumList', () {
    test('return nullptr for null or empty inputs', () {
      using((arena) {
        expect(copyDoubleList(arena, null), equals(ffi.nullptr));
        expect(copyDoubleList(arena, []), equals(ffi.nullptr));
        expect(allocDoubleList(arena, 0), equals(ffi.nullptr));
        expect(allocDoubleList(arena, -1), equals(ffi.nullptr));
        expect(copyIntList(arena, []), equals(ffi.nullptr));
        expect(copyEnumList(arena, null), equals(ffi.nullptr));
        expect(copyEnumList(arena, const []), equals(ffi.nullptr));
        expect(allocIntList(arena, 0), equals(ffi.nullptr));
        expect(allocIntList(arena, -1), equals(ffi.nullptr));
        expect(readEnumList(ffi.nullptr, 0, BasisStatus.fromValue), isEmpty);
      });
    });

    test('allocate, copy, and read values accurately', () {
      using((arena) {
        final doublePtr = copyDoubleList(arena, [1.5, -2.5, 0.0, 3.25]);
        expect(doublePtr, isNot(equals(ffi.nullptr)));
        expect(doublePtr[0], equals(1.5));
        expect(doublePtr[1], equals(-2.5));
        expect(doublePtr[2], equals(0.0));
        expect(doublePtr[3], equals(3.25));

        final allocDoublePtr = allocDoubleList(arena, 2);
        expect(allocDoublePtr, isNot(equals(ffi.nullptr)));
        allocDoublePtr[0] = -4.25;
        allocDoublePtr[1] = 7.5;
        expect(allocDoublePtr.asTypedList(2), equals([-4.25, 7.5]));

        final intPtr = copyIntList(arena, [10, -20, 0, 30]);
        expect(intPtr, isNot(equals(ffi.nullptr)));
        expect(intPtr[0], equals(10));
        expect(intPtr[1], equals(-20));
        expect(intPtr[2], equals(0));
        expect(intPtr[3], equals(30));

        const statuses = [
          BasisStatus.lower,
          BasisStatus.basic,
          BasisStatus.nonbasic,
        ];
        final enumPtr = copyEnumList(arena, statuses);
        expect(enumPtr, isNot(equals(ffi.nullptr)));
        expect(enumPtr[0], equals(BasisStatus.lower.value));
        expect(enumPtr[1], equals(BasisStatus.basic.value));
        expect(enumPtr[2], equals(BasisStatus.nonbasic.value));
        expect(
          readEnumList(enumPtr, statuses.length, BasisStatus.fromValue),
          equals(statuses),
        );

        final allocPtr = allocIntList(arena, 2);
        expect(allocPtr, isNot(equals(ffi.nullptr)));
        allocPtr[0] = IisStatus.notInConflict.value;
        allocPtr[1] = IisStatus.inConflict.value;
        expect(
          readEnumList(allocPtr, 2, IisStatus.fromValue),
          equals([IisStatus.notInConflict, IisStatus.inConflict]),
        );
      });
    });

    test('copyIntList rejects values outside 32-bit int range', () {
      using((arena) {
        expect(() => copyIntList(arena, [0x80000000]), throwsRangeError);
        expect(() => copyIntList(arena, [-0x80000001]), throwsRangeError);
      });
    });
  });

  group('checkAddMatrix', () {
    test('accepts null and matching matrix', () {
      expect(
        () => checkAddMatrix(
          null,
          expectedFormat: MatrixFormat.colwise,
          expectedRows: 2,
          expectedRowsLabel: 'numRow',
          expectedCols: 3,
          expectedColsLabel: 'cost.length',
        ),
        returnsNormally,
      );
      final m = Matrix.zeros(2, 3, format: MatrixFormat.colwise);
      expect(
        () => checkAddMatrix(
          m,
          expectedFormat: MatrixFormat.colwise,
          expectedRows: 2,
          expectedRowsLabel: 'numRow',
          expectedCols: 3,
          expectedColsLabel: 'cost.length',
        ),
        returnsNormally,
      );
    });

    test('rejects mismatched format, rows, or cols', () {
      final rowwise = Matrix.zeros(2, 3, format: MatrixFormat.rowwise);
      expect(
        () => checkAddMatrix(
          rowwise,
          expectedFormat: MatrixFormat.colwise,
          expectedRows: 2,
          expectedRowsLabel: 'numRow',
          expectedCols: 3,
          expectedColsLabel: 'cost.length',
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'a.format')),
      );

      final wrongRows = Matrix.zeros(1, 3, format: MatrixFormat.colwise);
      expect(
        () => checkAddMatrix(
          wrongRows,
          expectedFormat: MatrixFormat.colwise,
          expectedRows: 2,
          expectedRowsLabel: 'numRow',
          expectedCols: 3,
          expectedColsLabel: 'cost.length',
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'a.rows')),
      );

      final wrongCols = Matrix.zeros(2, 4, format: MatrixFormat.colwise);
      expect(
        () => checkAddMatrix(
          wrongCols,
          expectedFormat: MatrixFormat.colwise,
          expectedRows: 2,
          expectedRowsLabel: 'numRow',
          expectedCols: 3,
          expectedColsLabel: 'cost.length',
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'a.cols')),
      );
    });
  });

  group('checkHessian', () {
    Matcher throwsArg(String name) =>
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', name));

    test('accepts matching square colwise matrices', () {
      expect(() => checkHessian(Matrix.zeros(0, 0), 0), returnsNormally);
      expect(() => checkHessian(Matrix.zeros(3, 3), 3), returnsNormally);
      expect(
        () => checkHessian(Matrix.zeros(0, 0), 3, allowSmaller: true),
        returnsNormally,
      );
      expect(
        () => checkHessian(Matrix.zeros(2, 2), 3, allowSmaller: true),
        returnsNormally,
      );
      expect(
        () => checkHessian(Matrix.zeros(3, 3), 3, allowSmaller: true),
        returnsNormally,
      );
    });

    test('rejects rowwise, non-square, and mismatched dimensions', () {
      final rowwise = Matrix.zeros(2, 2, format: MatrixFormat.rowwise);
      expect(() => checkHessian(rowwise, 2), throwsArg('hessian.format'));

      final nonSquare = Matrix.zeros(2, 3);
      expect(() => checkHessian(nonSquare, 3), throwsArg('hessian'));

      // Exact dimension required when allowSmaller is false.
      expect(
        () => checkHessian(Matrix.zeros(2, 2), 3),
        throwsArg('hessian.cols'),
      );
      expect(
        () => checkHessian(Matrix.zeros(4, 4), 3),
        throwsArg('hessian.cols'),
      );

      // Exceeding numCol is rejected even when allowSmaller is true.
      expect(
        () => checkHessian(Matrix.zeros(4, 4), 3, allowSmaller: true),
        throwsArg('hessian.cols'),
      );
    });
  });

  group('copyOptionalMatrix and copyOptionalHessian', () {
    test('return zero and null pointers for null or empty matrix', () {
      using((arena) {
        final empty = Matrix.zeros(2, 2);
        for (final copy in [copyOptionalMatrix, copyOptionalHessian]) {
          for (final input in [null, empty]) {
            final (nnz, starts, index, value) = copy(arena, input);
            expect(nnz, equals(0));
            expect(starts, equals(ffi.nullptr));
            expect(index, equals(ffi.nullptr));
            expect(value, equals(ffi.nullptr));
          }
        }
      });
    });

    test('copyOptionalMatrix and sorted copyOptionalHessian copy buffers', () {
      final m = Matrix.fromDense([
        [1.0, 0.0],
        [0.0, 2.5],
      ]);
      using((arena) {
        for (final copy in [copyOptionalMatrix, copyOptionalHessian]) {
          final (nnz, starts, index, value) = copy(arena, m);
          expect(nnz, equals(2));
          expect(starts[0], equals(0));
          expect(starts[1], equals(1));
          expect(starts[2], equals(2));
          expect(index[0], equals(0));
          expect(index[1], equals(1));
          expect(value[0], equals(1.0));
          expect(value[1], equals(2.5));
        }
      });
    });

    test('copyOptionalHessian sorts unsorted CSC columns preserving pairs', () {
      // Column 0 has row indices [2, 0, 1] with values [30.0, 10.0, 20.0];
      // column 1 is empty; column 2 has [2, 1] with [50.0, 40.0].
      final unsorted = Matrix.fromCsc(
        rows: 3,
        cols: 3,
        colPointers: [0, 3, 3, 5],
        rowIndices: [2, 0, 1, 2, 1],
        values: [30.0, 10.0, 20.0, 50.0, 40.0],
      );
      using((arena) {
        final (nnz, starts, index, value) = copyOptionalHessian(
          arena,
          unsorted,
        );
        expect(nnz, equals(5));
        expect([for (var i = 0; i < 4; i++) starts[i]], equals([0, 3, 3, 5]));
        expect([
          for (var i = 0; i < nnz; i++) index[i],
        ], equals([0, 1, 2, 1, 2]));
        expect([
          for (var i = 0; i < nnz; i++) value[i],
        ], equals([10.0, 20.0, 30.0, 40.0, 50.0]));
      });
    });
  });

  group('checkIndex and checkIndexSet', () {
    test('checkIndex accepts indices in [0, dim) and rejects out of range', () {
      expect(() => checkIndex(0, 1, 'col'), returnsNormally);
      expect(() => checkIndex(2, 3, 'col'), returnsNormally);
      expect(
        () => checkIndex(0, 0, 'col'),
        throwsA(
          isA<RangeError>()
              .having((e) => e.invalidValue, 'invalidValue', 0)
              .having((e) => e.name, 'name', 'col'),
        ),
      );
      expect(() => checkIndex(-1, 3, 'col'), throwsRangeError);
      expect(() => checkIndex(3, 3, 'col'), throwsRangeError);
      expect(() => checkIndex(0x80000000, 3, 'col'), throwsRangeError);
    });

    test('checkIndexSet accepts empty and distinct in-range sets', () {
      expect(() => checkIndexSet(const [], 0, 'cols'), returnsNormally);
      expect(() => checkIndexSet([2, 0, 1], 3, 'cols'), returnsNormally);
    });

    test('checkIndexSet rejects out-of-range and duplicate indices', () {
      expect(() => checkIndexSet([0], 0, 'cols'), throwsRangeError);
      expect(() => checkIndexSet([-1], 3, 'cols'), throwsRangeError);
      expect(() => checkIndexSet([3], 3, 'cols'), throwsRangeError);
      expect(
        () => checkIndexSet([1, 0, 1], 3, 'cols'),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'cols[2]')),
      );
    });
  });

  group('withSparseEntry', () {
    test('copies valid sparse entries and invokes callback', () {
      var called = false;
      withSparseEntry([0, 2], [1.5, -3.0], 3, (nnz, indexPtr, valuePtr) {
        called = true;
        expect(nnz, equals(2));
        expect(indexPtr[0], equals(0));
        expect(indexPtr[1], equals(2));
        expect(valuePtr[0], equals(1.5));
        expect(valuePtr[1], equals(-3.0));
      });
      expect(called, isTrue);
    });

    test(
      'rejects mismatched lengths, out-of-bounds, duplicates, non-finite',
      () {
        expect(
          () => withSparseEntry([0], [1.0, 2.0], 2, (_, _, _) {}),
          throwsArgumentError,
        );
        expect(
          () => withSparseEntry([-1], [1.0], 2, (_, _, _) {}),
          throwsRangeError,
        );
        expect(
          () => withSparseEntry([2], [1.0], 2, (_, _, _) {}),
          throwsRangeError,
        );
        expect(
          () => withSparseEntry([1, 1], [1.0, 2.0], 2, (_, _, _) {}),
          throwsArgumentError,
        );
        expect(
          () => withSparseEntry([0], [double.infinity], 2, (_, _, _) {}),
          throwsArgumentError,
        );
      },
    );
  });

  group('withIndexSet', () {
    test('skips empty set and preserves order when sort is false', () {
      var called = false;
      withIndexSet(const [], 0, 'cols', (_, _, _) => called = true);
      expect(called, isFalse);

      final input = [2, 0, 1];
      withIndexSet(input, 3, 'cols', (_, count, setPtr) {
        called = true;
        expect(count, equals(3));
        expect(setPtr[0], equals(2));
        expect(setPtr[1], equals(0));
        expect(setPtr[2], equals(1));
      });
      expect(called, isTrue);
      expect(input, equals([2, 0, 1]));
    });

    test('passes sorted copy without mutating input when sort is true', () {
      var called = false;
      withIndexSet(const [], 0, 'rows', (_, _, _) => called = true, sort: true);
      expect(called, isFalse);

      final input = [2, 0, 1];
      withIndexSet(input, 3, 'rows', (_, count, setPtr) {
        called = true;
        expect(count, equals(3));
        expect(setPtr[0], equals(0));
        expect(setPtr[1], equals(1));
        expect(setPtr[2], equals(2));
      }, sort: true);
      expect(called, isTrue);
      expect(input, equals([2, 0, 1]));
    });

    test('rejects out-of-range and duplicate indices', () {
      expect(
        () => withIndexSet([-1], 2, 'rows', (_, _, _) {}, sort: true),
        throwsRangeError,
      );
      expect(
        () => withIndexSet([1, 1], 2, 'rows', (_, _, _) {}),
        throwsArgumentError,
      );
    });
  });

  group('withIndexSetBounds', () {
    test('skips callback on empty set and copies non-empty sets', () {
      var called = false;
      withIndexSetBounds(
        indices: const [],
        indicesName: 'cols',
        dim: 0,
        lower: const [],
        upper: const [],
        fn: (_, _, _, _) => called = true,
      );
      expect(called, isFalse);

      withIndexSetBounds(
        indices: [2, 0],
        indicesName: 'cols',
        dim: 3,
        lower: [-double.infinity, 1.0],
        upper: [5.0, double.infinity],
        fn: (count, setPtr, lowerPtr, upperPtr) {
          called = true;
          expect(count, equals(2));
          expect(setPtr[0], equals(2));
          expect(setPtr[1], equals(0));
          expect(lowerPtr[0], equals(-double.infinity));
          expect(lowerPtr[1], equals(1.0));
          expect(upperPtr[0], equals(5.0));
          expect(upperPtr[1], equals(double.infinity));
        },
      );
      expect(called, isTrue);
    });

    test('rejects invalid indices, length mismatch, and NaN bounds', () {
      void expectBad(
        List<int> indices,
        List<double> lower,
        List<double> upper,
        Matcher matcher,
      ) {
        expect(
          () => withIndexSetBounds(
            indices: indices,
            indicesName: 'cols',
            dim: 3,
            lower: lower,
            upper: upper,
            fn: (_, _, _, _) {},
          ),
          matcher,
        );
      }

      expectBad([3], [0.0], [1.0], throwsRangeError);
      expectBad([0, 0], [0.0, 0.0], [1.0, 1.0], throwsArgumentError);
      expectBad([0, 1], [0.0], [1.0, 1.0], throwsArgumentError);
      expectBad(const [], [0.0], const [], throwsArgumentError);
      expectBad([0], [0.0], [double.nan], throwsArgumentError);
    });
  });

  group('withBatchBoundsAndMatrix', () {
    test('validates and copies bounds and optional matrix', () {
      final m = Matrix.fromDense([
        [2.0, 0.0],
      ], format: MatrixFormat.rowwise);
      var called = false;
      withBatchBoundsAndMatrix(
        count: 1,
        countName: 'lower.length',
        lower: [-double.infinity],
        upper: [5.0],
        a: m,
        expectedFormat: MatrixFormat.rowwise,
        expectedRows: 1,
        expectedRowsLabel: 'lower.length',
        expectedCols: 2,
        expectedColsLabel: 'numCol',
        fn: (_, lowerPtr, upperPtr, nnz, startsPtr, indexPtr, valuePtr) {
          called = true;
          expect(lowerPtr[0], equals(-double.infinity));
          expect(upperPtr[0], equals(5.0));
          expect(nnz, equals(1));
          expect(startsPtr[0], equals(0));
          expect(startsPtr[1], equals(1));
          expect(indexPtr[0], equals(0));
          expect(valuePtr[0], equals(2.0));
        },
      );
      expect(called, isTrue);
    });

    test('rejects NaN bounds or length mismatch', () {
      expect(
        () => withBatchBoundsAndMatrix(
          count: 1,
          countName: 'lower.length',
          lower: [double.nan],
          upper: [1.0],
          a: null,
          expectedFormat: MatrixFormat.rowwise,
          expectedRows: 1,
          expectedRowsLabel: 'lower.length',
          expectedCols: 2,
          expectedColsLabel: 'numCol',
          fn: (_, _, _, _, _, _, _) {},
        ),
        throwsArgumentError,
      );
      expect(
        () => withBatchBoundsAndMatrix(
          count: 2,
          countName: 'lower.length',
          lower: [0.0],
          upper: [1.0, 2.0],
          a: null,
          expectedFormat: MatrixFormat.rowwise,
          expectedRows: 2,
          expectedRowsLabel: 'lower.length',
          expectedCols: 2,
          expectedColsLabel: 'numCol',
          fn: (_, _, _, _, _, _, _) {},
        ),
        throwsArgumentError,
      );
    });
  });
}
