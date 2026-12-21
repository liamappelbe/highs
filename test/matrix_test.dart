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
}
