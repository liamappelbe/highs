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

void main() {
  group('Matrix', () {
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

        expect(mat.rows, equals(3));
        expect(mat.cols, equals(3));
        expect(mat.format, equals(HighsMatrixFormat.colwise));
        expect(mat.nnz, equals(6));
        expect(mat.start, equals([0, 2, 4, 6]));
        expect(mat.index, equals([0, 2, 0, 1, 1, 2]));
        expect(mat.value, equals([1.0, 5.0, 2.0, 3.0, 4.0, 6.0]));
      });

      test('validates dimensions, pointers, and indices', () {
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
      });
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

        expect(mat.rows, equals(2));
        expect(mat.cols, equals(3));
        expect(mat.format, equals(HighsMatrixFormat.rowwise));
        expect(mat.nnz, equals(4));
        expect(mat.start, equals([0, 2, 4]));
        expect(mat.index, equals([0, 2, 1, 2]));
        expect(mat.value, equals([1.0, 2.0, 3.0, 4.0]));
      });

      test('validates rowPointers length and colIndices bounds', () {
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
      });
    });

    group('zeros and identity', () {
      test('zeros creates empty CSC and CSR matrices', () {
        final csc = Matrix.zeros(2, 4);
        expect(csc.rows, equals(2));
        expect(csc.cols, equals(4));
        expect(csc.format, equals(HighsMatrixFormat.colwise));
        expect(csc.nnz, equals(0));
        expect(csc.start, equals([0, 0, 0, 0, 0]));
        expect(csc.index, isEmpty);
        expect(csc.value, isEmpty);

        final csr = Matrix.zeros(2, 4, format: HighsMatrixFormat.rowwise);
        expect(csr.format, equals(HighsMatrixFormat.rowwise));
        expect(csr.nnz, equals(0));
        expect(csr.start, equals([0, 0, 0]));

        expect(() => Matrix.zeros(-1, 2), throwsArgumentError);
        expect(() => Matrix.zeros(2, -1), throwsArgumentError);
      });

      test('identity creates diagonal ones in CSC and CSR', () {
        final eye = Matrix.identity(3);
        expect(eye.rows, equals(3));
        expect(eye.cols, equals(3));
        expect(eye.format, equals(HighsMatrixFormat.colwise));
        expect(eye.nnz, equals(3));
        expect(eye.start, equals([0, 1, 2, 3]));
        expect(eye.index, equals([0, 1, 2]));
        expect(eye.value, equals([1.0, 1.0, 1.0]));

        final eyeCsr = Matrix.identity(0, format: HighsMatrixFormat.rowwise);
        expect(eyeCsr.rows, equals(0));
        expect(eyeCsr.cols, equals(0));
        expect(eyeCsr.nnz, equals(0));
        expect(eyeCsr.start, equals([0]));

        expect(() => Matrix.identity(-1), throwsArgumentError);
      });
    });

    group('fromDense', () {
      test('constructs CSC matrix for rectangular data', () {
        final mat = Matrix.fromDense([
          [1.0, 2.0, 0.0],
          [0.0, 3.0, 4.0],
        ]);

        expect(mat.rows, equals(2));
        expect(mat.cols, equals(3));
        expect(mat.format, equals(HighsMatrixFormat.colwise));
        expect(mat.nnz, equals(4));
        expect(mat.start, equals([0, 1, 3, 4]));
        expect(mat.index, equals([0, 0, 1, 1]));
        expect(mat.value, equals([1.0, 2.0, 3.0, 4.0]));
      });

      test('constructs CSR matrix for rectangular data', () {
        final mat = Matrix.fromDense([
          [1.0, 2.0, 0.0],
          [0.0, 3.0, 4.0],
        ], format: HighsMatrixFormat.rowwise);

        expect(mat.rows, equals(2));
        expect(mat.cols, equals(3));
        expect(mat.format, equals(HighsMatrixFormat.rowwise));
        expect(mat.nnz, equals(4));
        expect(mat.start, equals([0, 2, 4]));
        expect(mat.index, equals([0, 1, 1, 2]));
        expect(mat.value, equals([1.0, 2.0, 3.0, 4.0]));
      });

      test('handles all-zero and empty dense matrices', () {
        final allZero = Matrix.fromDense([
          [0.0, 0.0],
          [0.0, 0.0],
        ]);
        expect(allZero.rows, equals(2));
        expect(allZero.cols, equals(2));
        expect(allZero.nnz, equals(0));
        expect(allZero.start, equals([0, 0, 0]));

        final empty = Matrix.fromDense([]);
        expect(empty.rows, equals(0));
        expect(empty.cols, equals(0));
        expect(empty.nnz, equals(0));
        expect(empty.start, equals([0]));

        final emptyCols = Matrix.fromDense([[], []]);
        expect(emptyCols.rows, equals(2));
        expect(emptyCols.cols, equals(0));
        expect(emptyCols.nnz, equals(0));
        expect(emptyCols.start, equals([0]));
      });

      test('throws ArgumentError on jagged rows', () {
        expect(
          () => Matrix.fromDense([
            [1.0, 2.0],
            [3.0],
          ]),
          throwsArgumentError,
        );
      });
    });

    group('fromTriplets', () {
      test('sorts unsorted triplets into CSC', () {
        final mat = Matrix.fromTriplets(3, 3, [
          (2, 2, 6.0),
          (0, 0, 1.0),
          (1, 1, 3.0),
          (0, 1, 2.0),
          (2, 0, 5.0),
          (1, 2, 4.0),
        ]);

        expect(mat.rows, equals(3));
        expect(mat.cols, equals(3));
        expect(mat.format, equals(HighsMatrixFormat.colwise));
        expect(mat.nnz, equals(6));
        expect(mat.start, equals([0, 2, 4, 6]));
        expect(mat.index, equals([0, 2, 0, 1, 1, 2]));
        expect(mat.value, equals([1.0, 5.0, 2.0, 3.0, 4.0, 6.0]));
      });

      test('sorts unsorted triplets into CSR', () {
        final mat = Matrix.fromTriplets(2, 3, [
          (1, 2, 4.0),
          (0, 1, 2.0),
          (1, 1, 3.0),
          (0, 0, 1.0),
        ], format: HighsMatrixFormat.rowwise);

        expect(mat.rows, equals(2));
        expect(mat.cols, equals(3));
        expect(mat.format, equals(HighsMatrixFormat.rowwise));
        expect(mat.nnz, equals(4));
        expect(mat.start, equals([0, 2, 4]));
        expect(mat.index, equals([0, 1, 1, 2]));
        expect(mat.value, equals([1.0, 2.0, 3.0, 4.0]));
      });

      test('sums duplicate coordinates and drops zeros', () {
        final mat = Matrix.fromTriplets(2, 3, [
          (0, 0, 1.5),
          (0, 0, 2.5),
          (1, 0, 1.0),
          (1, 0, -0.5),
          (0, 1, 3.0),
          (0, 1, -3.0), // Cancels to 0.0 -> dropped
          (1, 2, 0.0), // Explicit 0.0 -> dropped
          (0, 0, -1.0),
        ]);

        expect(mat.rows, equals(2));
        expect(mat.cols, equals(3));
        expect(mat.nnz, equals(2));
        expect(mat.start, equals([0, 2, 2, 2]));
        expect(mat.index, equals([0, 1]));
        expect(mat.value, equals([3.0, 0.5]));
      });

      test('handles empty matrix and empty triplets', () {
        final empty = Matrix.fromTriplets(0, 0, []);
        expect(empty.rows, equals(0));
        expect(empty.cols, equals(0));
        expect(empty.nnz, equals(0));
        expect(empty.start, equals([0]));

        final sparseEmpty = Matrix.fromTriplets(3, 2, []);
        expect(sparseEmpty.rows, equals(3));
        expect(sparseEmpty.cols, equals(2));
        expect(sparseEmpty.nnz, equals(0));
        expect(sparseEmpty.start, equals([0, 0, 0]));
      });

      test('validates dimensions and bounds', () {
        expect(() => Matrix.fromTriplets(-1, 2, []), throwsArgumentError);
        expect(() => Matrix.fromTriplets(2, -1, []), throwsArgumentError);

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
      });
    });
  });
}
