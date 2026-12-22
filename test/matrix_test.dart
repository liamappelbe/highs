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

import 'package:highs/highs.dart';
import 'package:test/test.dart';

void _expectMatrix(
  Matrix mat, {
  required int rows,
  required int cols,
  MatrixFormat format = MatrixFormat.colwise,
  required List<int> start,
  List<int> index = const [],
  List<double> value = const [],
}) {
  expect(mat.rows, equals(rows));
  expect(mat.cols, equals(cols));
  expect(mat.format, equals(format));
  expect(mat.nnz, equals(value.length));
  expect(mat.start, equals(start));
  expect(mat.index, equals(index));
  expect(mat.value, equals(value));
}

void main() {
  group('Matrix', () {
    test('storage views are immutable', () {
      final mat = Matrix.fromDense([
        [1.0, 2.0],
        [3.0, 4.0],
      ]);
      expect(() => mat.start[0] = 99, throwsUnsupportedError);
      expect(() => mat.index[0] = 99, throwsUnsupportedError);
      expect(() => mat.value[0] = 99.0, throwsUnsupportedError);
    });

    group('fromCsc', () {
      test('constructs valid CSC matrix', () {
        final colPointers = [0, 2, 4, 6];
        final rowIndices = [0, 2, 0, 1, 1, 2];
        final values = [1.0, 5.0, 2.0, 3.0, 4.0, 6.0];
        final mat = Matrix.fromCsc(
          rows: 3,
          cols: 3,
          colPointers: colPointers,
          rowIndices: rowIndices,
          values: values,
        );

        // Mutating caller lists does not affect the matrix.
        colPointers[0] = 99;
        rowIndices[0] = 99;
        values[0] = 99.0;

        _expectMatrix(
          mat,
          rows: 3,
          cols: 3,
          start: [0, 2, 4, 6],
          index: [0, 2, 0, 1, 1, 2],
          value: [1.0, 5.0, 2.0, 3.0, 4.0, 6.0],
        );
      });

      test('allows unsorted distinct row indices within a column', () {
        final mat = Matrix.fromCsc(
          rows: 3,
          cols: 1,
          colPointers: [0, 2],
          rowIndices: [2, 0],
          values: [5.0, 1.0],
        );
        _expectMatrix(
          mat,
          rows: 3,
          cols: 1,
          start: [0, 2],
          index: [2, 0],
          value: [5.0, 1.0],
        );
      });

      test(
        'validates dimensions, pointers, indices, duplicates, and values',
        () {
          expect(
            () => Matrix.fromCsc(
              rows: -1,
              cols: 2,
              colPointers: [0, 0, 0],
              rowIndices: [],
              values: [],
            ),
            throwsArgumentError,
          );
          expect(
            () => Matrix.fromCsc(
              rows: 2,
              cols: -1,
              colPointers: [],
              rowIndices: [],
              values: [],
            ),
            throwsArgumentError,
          );
          expect(
            () => Matrix.fromCsc(
              rows: 0x80000000,
              cols: 0,
              colPointers: [0],
              rowIndices: [],
              values: [],
            ),
            throwsRangeError,
          );
          expect(
            () => Matrix.fromCsc(
              rows: 2,
              cols: 2,
              colPointers: [0, 1],
              rowIndices: [0],
              values: [1.0],
            ),
            throwsArgumentError,
          );
          expect(
            () => Matrix.fromCsc(
              rows: 2,
              cols: 2,
              colPointers: [0, 1, 2],
              rowIndices: [0],
              values: [1.0, 2.0],
            ),
            throwsArgumentError,
          );
          expect(
            () => Matrix.fromCsc(
              rows: 2,
              cols: 2,
              colPointers: [1, 1, 1],
              rowIndices: [0],
              values: [1.0],
            ),
            throwsArgumentError,
          );
          expect(
            () => Matrix.fromCsc(
              rows: 2,
              cols: 2,
              colPointers: [0, 2, 1],
              rowIndices: [0],
              values: [1.0],
            ),
            throwsArgumentError,
          );
          expect(
            () => Matrix.fromCsc(
              rows: 2,
              cols: 2,
              colPointers: [0, 1, 3],
              rowIndices: [0, 1],
              values: [1.0, 2.0],
            ),
            throwsArgumentError,
          );
          expect(
            () => Matrix.fromCsc(
              rows: 2,
              cols: 2,
              colPointers: [0, 1, 1],
              rowIndices: [-1],
              values: [1.0],
            ),
            throwsRangeError,
          );
          expect(
            () => Matrix.fromCsc(
              rows: 2,
              cols: 2,
              colPointers: [0, 1, 1],
              rowIndices: [2],
              values: [1.0],
            ),
            throwsRangeError,
          );
          // Duplicate row index in the same column.
          expect(
            () => Matrix.fromCsc(
              rows: 2,
              cols: 2,
              colPointers: [0, 2, 2],
              rowIndices: [1, 1],
              values: [1.0, 2.0],
            ),
            throwsArgumentError,
          );
          // Non-finite values.
          for (final bad in [
            double.nan,
            double.infinity,
            double.negativeInfinity,
          ]) {
            expect(
              () => Matrix.fromCsc(
                rows: 1,
                cols: 1,
                colPointers: [0, 1],
                rowIndices: [0],
                values: [bad],
              ),
              throwsArgumentError,
            );
          }
        },
      );
    });

    group('fromCsr', () {
      test('constructs valid CSR matrix', () {
        final mat = Matrix.fromCsr(
          rows: 2,
          cols: 3,
          rowPointers: [0, 2, 4],
          colIndices: [0, 2, 1, 2],
          values: [1.0, 2.0, 3.0, 4.0],
        );

        _expectMatrix(
          mat,
          rows: 2,
          cols: 3,
          format: MatrixFormat.rowwise,
          start: [0, 2, 4],
          index: [0, 2, 1, 2],
          value: [1.0, 2.0, 3.0, 4.0],
        );
      });

      test('validates rowPointers, colIndices bounds, and duplicates', () {
        expect(
          () => Matrix.fromCsr(
            rows: 2,
            cols: 3,
            rowPointers: [0, 1, 2, 3],
            colIndices: [0, 1, 2],
            values: [1.0, 2.0, 3.0],
          ),
          throwsArgumentError,
        );
        expect(
          () => Matrix.fromCsr(
            rows: 2,
            cols: 3,
            rowPointers: [0, 1, 1],
            colIndices: [3],
            values: [1.0],
          ),
          throwsRangeError,
        );
        expect(
          () => Matrix.fromCsr(
            rows: 2,
            cols: 3,
            rowPointers: [0, 2, 2],
            colIndices: [0, 0],
            values: [1.0, 2.0],
          ),
          throwsArgumentError,
        );
      });
    });

    group('zeros', () {
      test('creates empty CSC and CSR matrices and validates dimensions', () {
        _expectMatrix(
          Matrix.zeros(2, 4),
          rows: 2,
          cols: 4,
          start: [0, 0, 0, 0, 0],
        );
        _expectMatrix(
          Matrix.zeros(2, 4, format: MatrixFormat.rowwise),
          rows: 2,
          cols: 4,
          format: MatrixFormat.rowwise,
          start: [0, 0, 0],
        );

        expect(() => Matrix.zeros(-1, 2), throwsArgumentError);
        expect(() => Matrix.zeros(2, -1), throwsArgumentError);
        expect(() => Matrix.zeros(0x80000000, 0), throwsRangeError);
        expect(() => Matrix.zeros(0, 0x80000000), throwsRangeError);
      });
    });

    group('fromDense', () {
      test('constructs CSC and CSR matrices for rectangular data', () {
        final dense = [
          [1.0, 2.0, 0.0],
          [0.0, 3.0, 4.0],
        ];
        _expectMatrix(
          Matrix.fromDense(dense),
          rows: 2,
          cols: 3,
          start: [0, 1, 3, 4],
          index: [0, 0, 1, 1],
          value: [1.0, 2.0, 3.0, 4.0],
        );
        _expectMatrix(
          Matrix.fromDense(dense, format: MatrixFormat.rowwise),
          rows: 2,
          cols: 3,
          format: MatrixFormat.rowwise,
          start: [0, 2, 4],
          index: [0, 1, 1, 2],
          value: [1.0, 2.0, 3.0, 4.0],
        );
      });

      test('handles all-zero and empty dense matrices', () {
        _expectMatrix(
          Matrix.fromDense([
            [0.0, 0.0],
            [0.0, 0.0],
          ]),
          rows: 2,
          cols: 2,
          start: [0, 0, 0],
        );
        _expectMatrix(Matrix.fromDense([]), rows: 0, cols: 0, start: [0]);
        _expectMatrix(Matrix.fromDense([[], []]), rows: 2, cols: 0, start: [0]);
      });

      test('rejects jagged rows and non-finite entries', () {
        expect(
          () => Matrix.fromDense([
            [1.0, 2.0],
            [3.0],
          ]),
          throwsArgumentError,
        );
        for (final format in MatrixFormat.values) {
          for (final bad in [
            double.nan,
            double.infinity,
            double.negativeInfinity,
          ]) {
            expect(
              () => Matrix.fromDense([
                [1.0, 2.0],
                [3.0, bad],
              ], format: format),
              throwsA(
                isA<ArgumentError>().having(
                  (e) => e.name,
                  'name',
                  'matrix[1][1]',
                ),
              ),
            );
          }
          expect(
            () => Matrix.fromDense([
              [1.0, double.nan],
              [3.0, 4.0],
            ], format: format),
            throwsA(
              isA<ArgumentError>().having(
                (e) => e.name,
                'name',
                'matrix[0][1]',
              ),
            ),
          );
        }
      });
    });

    group('fromTriplets', () {
      test('sorts unsorted triplets into CSC and CSR', () {
        _expectMatrix(
          Matrix.fromTriplets(3, 3, [
            (2, 2, 6.0),
            (0, 0, 1.0),
            (1, 1, 3.0),
            (0, 1, 2.0),
            (2, 0, 5.0),
            (1, 2, 4.0),
          ]),
          rows: 3,
          cols: 3,
          start: [0, 2, 4, 6],
          index: [0, 2, 0, 1, 1, 2],
          value: [1.0, 5.0, 2.0, 3.0, 4.0, 6.0],
        );

        _expectMatrix(
          Matrix.fromTriplets(2, 3, [
            (1, 2, 4.0),
            (0, 1, 2.0),
            (1, 1, 3.0),
            (0, 0, 1.0),
          ], format: MatrixFormat.rowwise),
          rows: 2,
          cols: 3,
          format: MatrixFormat.rowwise,
          start: [0, 2, 4],
          index: [0, 1, 1, 2],
          value: [1.0, 2.0, 3.0, 4.0],
        );
      });

      test('sums duplicate coordinates and drops zeros', () {
        _expectMatrix(
          Matrix.fromTriplets(2, 3, [
            (0, 0, 1.5),
            (0, 0, 2.5),
            (1, 0, 1.0),
            (1, 0, -0.5),
            (0, 1, 3.0),
            (0, 1, -3.0), // Cancels to 0.0 -> dropped
            (1, 2, 0.0), // Explicit 0.0 -> dropped
            (0, 0, -1.0),
          ]),
          rows: 2,
          cols: 3,
          start: [0, 2, 2, 2],
          index: [0, 1],
          value: [3.0, 0.5],
        );
      });

      test('handles empty matrix and empty triplets', () {
        _expectMatrix(
          Matrix.fromTriplets(0, 0, []),
          rows: 0,
          cols: 0,
          start: [0],
        );
        _expectMatrix(
          Matrix.fromTriplets(3, 2, []),
          rows: 3,
          cols: 2,
          start: [0, 0, 0],
        );
      });

      test('validates dimensions, bounds, and finite values', () {
        expect(() => Matrix.fromTriplets(-1, 2, []), throwsArgumentError);
        expect(() => Matrix.fromTriplets(2, -1, []), throwsArgumentError);
        expect(() => Matrix.fromTriplets(0x80000000, 0, []), throwsRangeError);

        expect(
          () => Matrix.fromTriplets(2, 2, [(-1, 0, 1.0)]),
          throwsRangeError,
        );
        expect(
          () => Matrix.fromTriplets(2, 2, [(2, 0, 1.0)]),
          throwsRangeError,
        );
        expect(
          () => Matrix.fromTriplets(2, 2, [(0, -1, 1.0)]),
          throwsRangeError,
        );
        expect(
          () => Matrix.fromTriplets(2, 2, [(0, 2, 1.0)]),
          throwsRangeError,
        );

        for (final bad in [
          double.nan,
          double.infinity,
          double.negativeInfinity,
        ]) {
          expect(
            () => Matrix.fromTriplets(2, 2, [(0, 0, bad)]),
            throwsArgumentError,
          );
        }
        // Sum overflows to infinity.
        expect(
          () => Matrix.fromTriplets(2, 2, [
            (0, 0, double.maxFinite),
            (0, 0, double.maxFinite),
          ]),
          throwsArgumentError,
        );
      });
    });
  });

  group('CsrMatrixBuilder', () {
    test('builds empty matrices including zero columns', () {
      final empty = CsrMatrixBuilder(cols: 3);
      expect(empty.rows, equals(0));
      expect(empty.cols, equals(3));
      expect(empty.nnz, equals(0));
      _expectMatrix(
        empty.build(),
        rows: 0,
        cols: 3,
        format: MatrixFormat.rowwise,
        start: [0],
      );

      final zeroCols = CsrMatrixBuilder(cols: 0);
      expect(zeroCols.endRow(), equals(0));
      expect(zeroCols.addRow([], []), equals(1));
      expect(zeroCols.rows, equals(2));
      expect(zeroCols.cols, equals(0));
      expect(zeroCols.nnz, equals(0));
      _expectMatrix(
        zeroCols.build(),
        rows: 2,
        cols: 0,
        format: MatrixFormat.rowwise,
        start: [0, 0, 0],
      );
    });

    test('streams entries, empty rows, unsorted indices, and explicit 0.0', () {
      final b = CsrMatrixBuilder(cols: 4);
      // Row 0: unsorted distinct indices with explicit 0.0.
      b.addEntry(3, 4.0);
      expect(b.rows, equals(0));
      expect(b.nnz, equals(1));
      b.addEntry(0, 0.0);
      b.addEntry(1, -2.5);
      expect(b.nnz, equals(3));
      expect(b.endRow(), equals(0));
      expect(b.rows, equals(1));

      // Row 1: empty row.
      expect(b.endRow(), equals(1));
      expect(b.rows, equals(2));
      expect(b.nnz, equals(3));

      // Row 2: single entry.
      b.addEntry(2, 7.0);
      expect(b.endRow(), equals(2));

      final mat = b.build();
      _expectMatrix(
        mat,
        rows: 3,
        cols: 4,
        format: MatrixFormat.rowwise,
        start: [0, 3, 3, 4],
        index: [3, 0, 1, 2],
        value: [4.0, 0.0, -2.5, 7.0],
      );

      // Parity with Matrix.fromCsr.
      final ref = Matrix.fromCsr(
        rows: 3,
        cols: 4,
        rowPointers: [0, 3, 3, 4],
        colIndices: [3, 0, 1, 2],
        values: [4.0, 0.0, -2.5, 7.0],
      );
      expect(mat.start, equals(ref.start));
      expect(mat.index, equals(ref.index));
      expect(mat.value, equals(ref.value));
    });

    test('interleaves addEntry/endRow with addRow', () {
      final b = CsrMatrixBuilder(cols: 3);
      expect(b.addRow([0, 2], [1.0, 2.0]), equals(0));
      b.addEntry(1, 3.0);
      expect(b.endRow(), equals(1));
      expect(b.addRow([], []), equals(2));
      expect(b.addRow([2, 0], [5.0, 0.0]), equals(3));

      expect(b.rows, equals(4));
      expect(b.cols, equals(3));
      expect(b.nnz, equals(5));
      _expectMatrix(
        b.build(),
        rows: 4,
        cols: 3,
        format: MatrixFormat.rowwise,
        start: [0, 2, 3, 3, 5],
        index: [0, 2, 1, 2, 0],
        value: [1.0, 2.0, 3.0, 5.0, 0.0],
      );
    });

    test('handles dense rows with buffer growth and duplicate checks', () {
      const cols = 30;
      final b = CsrMatrixBuilder(cols: cols);
      // Stream 25 entries (exceeds initial buffer capacity of 16).
      for (var c = 24; c >= 0; c--) {
        b.addEntry(c, c * 1.5);
      }
      // Duplicate rejection leaves open row intact.
      expect(() => b.addEntry(0, 9.0), throwsA(isA<AssertionError>()));
      expect(() => b.addEntry(24, 9.0), throwsA(isA<AssertionError>()));
      expect(b.nnz, equals(25));

      // Can continue adding valid entries after failed duplicate check.
      b.addEntry(25, 37.5);
      expect(b.endRow(), equals(0));

      // Subsequent row can reuse the same indices.
      expect(
        b.addRow(
          [for (var c = 0; c < 20; c++) c],
          [for (var c = 0; c < 20; c++) c.toDouble()],
        ),
        equals(1),
      );
      // Duplicate rejection in addRow leaves builder state unchanged.
      expect(
        () => b.addRow(
          [for (var c = 0; c < 20; c++) c, 5],
          [for (var c = 0; c < 21; c++) 1.0],
        ),
        throwsA(isA<AssertionError>()),
      );
      expect(b.rows, equals(2));
      expect(b.nnz, equals(46));

      // Subsequent dense row reusing the same indices succeeds.
      expect(
        b.addRow(
          [for (var c = 0; c < 20; c++) c],
          [for (var c = 0; c < 20; c++) c + 1.0],
        ),
        equals(2),
      );
      expect(b.rows, equals(3));
      expect(b.nnz, equals(66));

      // Mid-slice NaN failure in addRow leaves builder state unchanged.
      expect(
        () => b.addRow(
          [for (var c = 0; c < 20; c++) c],
          [for (var c = 0; c < 20; c++) c == 18 ? double.nan : 1.0],
        ),
        throwsA(isA<AssertionError>()),
      );
      expect(b.rows, equals(3));
      expect(b.nnz, equals(66));

      // Subsequent dense row reusing the same indices succeeds.
      expect(
        b.addRow(
          [for (var c = 0; c < 20; c++) c],
          [for (var c = 0; c < 20; c++) c + 2.0],
        ),
        equals(3),
      );

      final mat = b.build();
      expect(mat.rows, equals(4));
      expect(mat.cols, equals(cols));
      expect(mat.nnz, equals(86));
      expect(mat.start, equals([0, 26, 46, 66, 86]));
    });

    test('grows row pointer buffer beyond initial capacity', () {
      const numRows = 20;
      final b = CsrMatrixBuilder(cols: 4);
      for (var r = 0; r < numRows; r++) {
        if (r.isEven) {
          b.addEntry(r % 4, r + 1.0);
          expect(b.endRow(), equals(r));
        } else {
          expect(b.addRow([r % 4], [r + 1.0]), equals(r));
        }
      }
      final mat = b.build();
      _expectMatrix(
        mat,
        rows: numRows,
        cols: 4,
        format: MatrixFormat.rowwise,
        start: [for (var i = 0; i <= numRows; i++) i],
        index: [for (var r = 0; r < numRows; r++) r % 4],
        value: [for (var r = 0; r < numRows; r++) r + 1.0],
      );
    });

    test(
      'build is non-destructive and produces independent immutable views',
      () {
        final b = CsrMatrixBuilder(cols: 3);
        b.addRow([0, 2], [1.0, 2.0]);
        final first = b.build();

        // Mutating builder after build does not affect first snapshot.
        b.addRow([1], [3.0]);
        final second = b.build();

        _expectMatrix(
          first,
          rows: 1,
          cols: 3,
          format: MatrixFormat.rowwise,
          start: [0, 2],
          index: [0, 2],
          value: [1.0, 2.0],
        );
        _expectMatrix(
          second,
          rows: 2,
          cols: 3,
          format: MatrixFormat.rowwise,
          start: [0, 2, 3],
          index: [0, 2, 1],
          value: [1.0, 2.0, 3.0],
        );

        // Exact-sized buffers and unmodifiable views.
        expect(
          first.start.buffer.lengthInBytes,
          equals(first.start.length * 4),
        );
        expect(
          first.index.buffer.lengthInBytes,
          equals(first.index.length * 4),
        );
        expect(
          first.value.buffer.lengthInBytes,
          equals(first.value.length * 8),
        );
        expect(() => first.start[0] = 99, throwsUnsupportedError);
        expect(() => first.index[0] = 99, throwsUnsupportedError);
        expect(() => first.value[0] = 99.0, throwsUnsupportedError);
      },
    );

    test('asserts preconditions and leaves builder uncorrupted on failure', () {
      expect(() => CsrMatrixBuilder(cols: -1), throwsA(isA<AssertionError>()));
      expect(
        () => CsrMatrixBuilder(cols: 0x80000000),
        throwsA(isA<AssertionError>()),
      );

      final b = CsrMatrixBuilder(cols: 3);
      b.addRow([0], [1.0]);

      // Out-of-range minor index in addEntry.
      expect(() => b.addEntry(-1, 1.0), throwsA(isA<AssertionError>()));
      expect(() => b.addEntry(3, 1.0), throwsA(isA<AssertionError>()));
      // Non-finite values in addEntry.
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => b.addEntry(0, bad), throwsA(isA<AssertionError>()));
      }
      expect(b.rows, equals(1));
      expect(b.nnz, equals(1));

      // Failed checks on open row leave open row usable and do not pollute
      // duplicate tracking.
      b.addEntry(1, 2.0);
      expect(() => b.addEntry(1, 3.0), throwsA(isA<AssertionError>()));
      expect(() => b.addEntry(2, double.nan), throwsA(isA<AssertionError>()));
      expect(() => b.addEntry(5, 1.0), throwsA(isA<AssertionError>()));
      expect(b.nnz, equals(2));

      // AssertionError when uncommitted entries exist.
      expect(() => b.addRow([0], [1.0]), throwsA(isA<AssertionError>()));
      expect(() => b.build(), throwsA(isA<AssertionError>()));

      // Finalizing the open row succeeds cleanly (including col 2 after NaN).
      b.addEntry(2, 4.0);
      expect(b.endRow(), equals(1));
      expect(b.rows, equals(2));
      expect(b.nnz, equals(3));

      // Failed addRow calls leave builder untouched.
      expect(() => b.addRow([0, 1], [1.0]), throwsA(isA<AssertionError>()));
      expect(
        () => b.addRow([0, 3], [1.0, 2.0]),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => b.addRow([0, -1], [1.0, 2.0]),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => b.addRow([0, 0], [1.0, 2.0]),
        throwsA(isA<AssertionError>()),
      );
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => b.addRow([0, 1], [1.0, bad]),
          throwsA(isA<AssertionError>()),
        );
      }

      expect(b.rows, equals(2));
      expect(b.nnz, equals(3));
      _expectMatrix(
        b.build(),
        rows: 2,
        cols: 3,
        format: MatrixFormat.rowwise,
        start: [0, 1, 3],
        index: [0, 1, 2],
        value: [1.0, 2.0, 4.0],
      );
    });
  });

  group('CscMatrixBuilder', () {
    test('builds empty matrices including zero rows', () {
      final empty = CscMatrixBuilder(rows: 3);
      expect(empty.rows, equals(3));
      expect(empty.cols, equals(0));
      expect(empty.nnz, equals(0));
      _expectMatrix(empty.build(), rows: 3, cols: 0, start: [0]);

      final zeroRows = CscMatrixBuilder(rows: 0);
      expect(zeroRows.endCol(), equals(0));
      expect(zeroRows.addCol([], []), equals(1));
      expect(zeroRows.rows, equals(0));
      expect(zeroRows.cols, equals(2));
      expect(zeroRows.nnz, equals(0));
      _expectMatrix(zeroRows.build(), rows: 0, cols: 2, start: [0, 0, 0]);
    });

    test('streams entries, empty cols, unsorted indices, and explicit 0.0', () {
      final b = CscMatrixBuilder(rows: 4);
      // Col 0: unsorted distinct indices with explicit 0.0.
      b.addEntry(3, 4.0);
      expect(b.cols, equals(0));
      expect(b.nnz, equals(1));
      b.addEntry(0, 0.0);
      b.addEntry(1, -2.5);
      expect(b.nnz, equals(3));
      expect(b.endCol(), equals(0));
      expect(b.cols, equals(1));

      // Col 1: empty column.
      expect(b.endCol(), equals(1));
      expect(b.cols, equals(2));
      expect(b.nnz, equals(3));

      // Col 2: single entry.
      b.addEntry(2, 7.0);
      expect(b.endCol(), equals(2));

      final mat = b.build();
      _expectMatrix(
        mat,
        rows: 4,
        cols: 3,
        start: [0, 3, 3, 4],
        index: [3, 0, 1, 2],
        value: [4.0, 0.0, -2.5, 7.0],
      );

      // Parity with Matrix.fromCsc.
      final ref = Matrix.fromCsc(
        rows: 4,
        cols: 3,
        colPointers: [0, 3, 3, 4],
        rowIndices: [3, 0, 1, 2],
        values: [4.0, 0.0, -2.5, 7.0],
      );
      expect(mat.start, equals(ref.start));
      expect(mat.index, equals(ref.index));
      expect(mat.value, equals(ref.value));
    });

    test('interleaves addEntry/endCol with addCol', () {
      final b = CscMatrixBuilder(rows: 3);
      expect(b.addCol([0, 2], [1.0, 2.0]), equals(0));
      b.addEntry(1, 3.0);
      expect(b.endCol(), equals(1));
      expect(b.addCol([], []), equals(2));
      expect(b.addCol([2, 0], [5.0, 0.0]), equals(3));

      expect(b.rows, equals(3));
      expect(b.cols, equals(4));
      expect(b.nnz, equals(5));
      _expectMatrix(
        b.build(),
        rows: 3,
        cols: 4,
        start: [0, 2, 3, 3, 5],
        index: [0, 2, 1, 2, 0],
        value: [1.0, 2.0, 3.0, 5.0, 0.0],
      );
    });

    test('handles dense cols with buffer growth and duplicate checks', () {
      const rows = 30;
      final b = CscMatrixBuilder(rows: rows);
      for (var r = 24; r >= 0; r--) {
        b.addEntry(r, r * 1.5);
      }
      expect(() => b.addEntry(0, 9.0), throwsA(isA<AssertionError>()));
      expect(() => b.addEntry(24, 9.0), throwsA(isA<AssertionError>()));
      expect(b.nnz, equals(25));

      b.addEntry(25, 37.5);
      expect(b.endCol(), equals(0));

      expect(
        b.addCol(
          [for (var r = 0; r < 20; r++) r],
          [for (var r = 0; r < 20; r++) r.toDouble()],
        ),
        equals(1),
      );
      expect(
        () => b.addCol(
          [for (var r = 0; r < 20; r++) r, 5],
          [for (var r = 0; r < 21; r++) 1.0],
        ),
        throwsA(isA<AssertionError>()),
      );
      expect(b.cols, equals(2));
      expect(b.nnz, equals(46));

      expect(
        b.addCol(
          [for (var r = 0; r < 20; r++) r],
          [for (var r = 0; r < 20; r++) r + 1.0],
        ),
        equals(2),
      );
      expect(b.cols, equals(3));
      expect(b.nnz, equals(66));

      expect(
        () => b.addCol(
          [for (var r = 0; r < 20; r++) r],
          [for (var r = 0; r < 20; r++) r == 18 ? double.nan : 1.0],
        ),
        throwsA(isA<AssertionError>()),
      );
      expect(b.cols, equals(3));
      expect(b.nnz, equals(66));

      expect(
        b.addCol(
          [for (var r = 0; r < 20; r++) r],
          [for (var r = 0; r < 20; r++) r + 2.0],
        ),
        equals(3),
      );

      final mat = b.build();
      expect(mat.rows, equals(rows));
      expect(mat.cols, equals(4));
      expect(mat.nnz, equals(86));
      expect(mat.start, equals([0, 26, 46, 66, 86]));
    });

    test('grows col pointer buffer beyond initial capacity', () {
      const numCols = 20;
      final b = CscMatrixBuilder(rows: 4);
      for (var c = 0; c < numCols; c++) {
        if (c.isEven) {
          b.addEntry(c % 4, c + 1.0);
          expect(b.endCol(), equals(c));
        } else {
          expect(b.addCol([c % 4], [c + 1.0]), equals(c));
        }
      }
      final mat = b.build();
      _expectMatrix(
        mat,
        rows: 4,
        cols: numCols,
        start: [for (var i = 0; i <= numCols; i++) i],
        index: [for (var c = 0; c < numCols; c++) c % 4],
        value: [for (var c = 0; c < numCols; c++) c + 1.0],
      );
    });

    test(
      'build is non-destructive and produces independent immutable views',
      () {
        final b = CscMatrixBuilder(rows: 3);
        b.addCol([0, 2], [1.0, 2.0]);
        final first = b.build();

        b.addCol([1], [3.0]);
        final second = b.build();

        _expectMatrix(
          first,
          rows: 3,
          cols: 1,
          start: [0, 2],
          index: [0, 2],
          value: [1.0, 2.0],
        );
        _expectMatrix(
          second,
          rows: 3,
          cols: 2,
          start: [0, 2, 3],
          index: [0, 2, 1],
          value: [1.0, 2.0, 3.0],
        );

        expect(
          first.start.buffer.lengthInBytes,
          equals(first.start.length * 4),
        );
        expect(
          first.index.buffer.lengthInBytes,
          equals(first.index.length * 4),
        );
        expect(
          first.value.buffer.lengthInBytes,
          equals(first.value.length * 8),
        );
        expect(() => first.start[0] = 99, throwsUnsupportedError);
        expect(() => first.index[0] = 99, throwsUnsupportedError);
        expect(() => first.value[0] = 99.0, throwsUnsupportedError);
      },
    );

    test('asserts preconditions and leaves builder uncorrupted on failure', () {
      expect(() => CscMatrixBuilder(rows: -1), throwsA(isA<AssertionError>()));
      expect(
        () => CscMatrixBuilder(rows: 0x80000000),
        throwsA(isA<AssertionError>()),
      );

      final b = CscMatrixBuilder(rows: 3);
      b.addCol([0], [1.0]);

      expect(() => b.addEntry(-1, 1.0), throwsA(isA<AssertionError>()));
      expect(() => b.addEntry(3, 1.0), throwsA(isA<AssertionError>()));
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => b.addEntry(0, bad), throwsA(isA<AssertionError>()));
      }
      expect(b.cols, equals(1));
      expect(b.nnz, equals(1));

      b.addEntry(1, 2.0);
      expect(() => b.addEntry(1, 3.0), throwsA(isA<AssertionError>()));
      expect(() => b.addEntry(2, double.nan), throwsA(isA<AssertionError>()));
      expect(() => b.addEntry(5, 1.0), throwsA(isA<AssertionError>()));
      expect(b.nnz, equals(2));

      expect(() => b.addCol([0], [1.0]), throwsA(isA<AssertionError>()));
      expect(() => b.build(), throwsA(isA<AssertionError>()));

      b.addEntry(2, 4.0);
      expect(b.endCol(), equals(1));
      expect(b.cols, equals(2));
      expect(b.nnz, equals(3));

      expect(() => b.addCol([0, 1], [1.0]), throwsA(isA<AssertionError>()));
      expect(
        () => b.addCol([0, 3], [1.0, 2.0]),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => b.addCol([0, -1], [1.0, 2.0]),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => b.addCol([0, 0], [1.0, 2.0]),
        throwsA(isA<AssertionError>()),
      );
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => b.addCol([0, 1], [1.0, bad]),
          throwsA(isA<AssertionError>()),
        );
      }

      expect(b.cols, equals(2));
      expect(b.nnz, equals(3));
      _expectMatrix(
        b.build(),
        rows: 3,
        cols: 2,
        start: [0, 1, 3],
        index: [0, 1, 2],
        value: [1.0, 2.0, 4.0],
      );
    });
  });
}
