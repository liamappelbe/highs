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
import 'package:test/test.dart';

void main() {
  group('HiGHS bindings', () {
    test('library version and ABI sanity', () {
      final version = Highs_version().cast<Utf8>().toDartString();
      expect(version, equals('1.16.1'));
      expect(Highs_versionMajor(), equals(1));
      expect(Highs_versionMinor(), equals(16));
      expect(Highs_versionPatch(), equals(1));

      final highs = Highs_create();
      expect(highs.address, isNonZero);
      try {
        expect(Highs_getSizeofHighsInt(highs), equals(ffi.sizeOf<HighsInt>()));
        expect(ffi.sizeOf<HighsInt>(), equals(4));
      } finally {
        Highs_destroy(highs);
      }
    });

    test('solves LP with one-shot Highs_lpCall', () {
      // min  x0 + x1
      // s.t. x1 <= 7
      //      5 <= x0 + 2*x1 <= 15
      //      6 <= 3*x0 + 2*x1
      //      0 <= x0 <= 4
      //      1 <= x1
      //
      // Expected:
      //   status: optimal
      //   x* = [0.5, 2.25]
      //   obj* = 2.75
      using((arena) {
        const numCol = 2;
        const numRow = 3;
        const numNz = 5;

        final colCost = arena<ffi.Double>(numCol)
          ..[0] = 1.0
          ..[1] = 1.0;
        final colLower = arena<ffi.Double>(numCol)
          ..[0] = 0.0
          ..[1] = 1.0;
        final colUpper = arena<ffi.Double>(numCol)
          ..[0] = 4.0
          ..[1] = double.infinity;

        final rowLower = arena<ffi.Double>(numRow)
          ..[0] = double.negativeInfinity
          ..[1] = 5.0
          ..[2] = 6.0;
        final rowUpper = arena<ffi.Double>(numRow)
          ..[0] = 7.0
          ..[1] = 15.0
          ..[2] = double.infinity;

        final aStart = arena<HighsInt>(numCol)
          ..[0] = 0
          ..[1] = 2;
        final aIndex = arena<HighsInt>(numNz)
          ..[0] = 1
          ..[1] = 2
          ..[2] = 0
          ..[3] = 1
          ..[4] = 2;
        final aValue = arena<ffi.Double>(numNz)
          ..[0] = 1.0
          ..[1] = 3.0
          ..[2] = 1.0
          ..[3] = 2.0
          ..[4] = 2.0;

        final colValue = arena<ffi.Double>(numCol);
        final colDual = arena<ffi.Double>(numCol);
        final rowValue = arena<ffi.Double>(numRow);
        final rowDual = arena<ffi.Double>(numRow);
        final colBasisStatus = arena<HighsInt>(numCol);
        final rowBasisStatus = arena<HighsInt>(numRow);
        final modelStatus = arena<HighsInt>();

        final status = Highs_lpCall(
          numCol,
          numRow,
          numNz,
          kHighsMatrixFormatColwise,
          kHighsObjSenseMinimize,
          0.0,
          colCost,
          colLower,
          colUpper,
          rowLower,
          rowUpper,
          aStart,
          aIndex,
          aValue,
          colValue,
          colDual,
          rowValue,
          rowDual,
          colBasisStatus,
          rowBasisStatus,
          modelStatus,
        );

        expect(status, equals(kHighsStatusOk));
        expect(modelStatus.value, equals(kHighsModelStatusOptimal));
        expect(colValue[0], closeTo(0.5, 1e-6));
        expect(colValue[1], closeTo(2.25, 1e-6));
        expect(rowValue[0], closeTo(2.25, 1e-6));
        expect(rowValue[1], closeTo(5.0, 1e-6));
        expect(rowValue[2], closeTo(6.0, 1e-6));
      });
    });

    test('solves LP with stateful Highs instance', () {
      using((arena) {
        const numCol = 2;
        const numRow = 3;
        const numNz = 5;

        final colCost = arena<ffi.Double>(numCol)
          ..[0] = 1.0
          ..[1] = 1.0;
        final colLower = arena<ffi.Double>(numCol)
          ..[0] = 0.0
          ..[1] = 1.0;
        final colUpper = arena<ffi.Double>(numCol)
          ..[0] = 4.0
          ..[1] = double.infinity;

        final rowLower = arena<ffi.Double>(numRow)
          ..[0] = double.negativeInfinity
          ..[1] = 5.0
          ..[2] = 6.0;
        final rowUpper = arena<ffi.Double>(numRow)
          ..[0] = 7.0
          ..[1] = 15.0
          ..[2] = double.infinity;

        final aStart = arena<HighsInt>(numCol)
          ..[0] = 0
          ..[1] = 2;
        final aIndex = arena<HighsInt>(numNz)
          ..[0] = 1
          ..[1] = 2
          ..[2] = 0
          ..[3] = 1
          ..[4] = 2;
        final aValue = arena<ffi.Double>(numNz)
          ..[0] = 1.0
          ..[1] = 3.0
          ..[2] = 1.0
          ..[3] = 2.0
          ..[4] = 2.0;

        final highs = Highs_create();
        expect(highs.address, isNonZero);

        try {
          final outputFlag = 'output_flag'.toNativeUtf8(allocator: arena);
          expect(
            Highs_setBoolOptionValue(highs, outputFlag.cast(), 0),
            equals(kHighsStatusOk),
          );

          expect(
            Highs_passLp(
              highs,
              numCol,
              numRow,
              numNz,
              kHighsMatrixFormatColwise,
              kHighsObjSenseMinimize,
              0.0,
              colCost,
              colLower,
              colUpper,
              rowLower,
              rowUpper,
              aStart,
              aIndex,
              aValue,
            ),
            equals(kHighsStatusOk),
          );

          expect(Highs_run(highs), equals(kHighsStatusOk));
          expect(Highs_getModelStatus(highs), equals(kHighsModelStatusOptimal));
          expect(Highs_getObjectiveValue(highs), closeTo(2.75, 1e-6));

          final colValue = arena<ffi.Double>(numCol);
          final colDual = arena<ffi.Double>(numCol);
          final rowValue = arena<ffi.Double>(numRow);
          final rowDual = arena<ffi.Double>(numRow);

          expect(
            Highs_getSolution(highs, colValue, colDual, rowValue, rowDual),
            equals(kHighsStatusOk),
          );
          expect(colValue[0], closeTo(0.5, 1e-6));
          expect(colValue[1], closeTo(2.25, 1e-6));
        } finally {
          Highs_destroy(highs);
        }
      });
    });

    test('solves MIP with one-shot Highs_mipCall', () {
      // min  2*x0 + 3*x1
      // s.t. x0 + 2*x1 >= 5
      //      3*x0 + 2*x1 >= 6
      //      0 <= x0 <= 4, 1 <= x1 <= 7, x0, x1 integer
      //
      // Expected:
      //   status: optimal
      //   x* = [1, 2], obj* = 8
      using((arena) {
        const numCol = 2;
        const numRow = 2;
        const numNz = 4;

        final colCost = arena<ffi.Double>(numCol)
          ..[0] = 2.0
          ..[1] = 3.0;
        final colLower = arena<ffi.Double>(numCol)
          ..[0] = 0.0
          ..[1] = 1.0;
        final colUpper = arena<ffi.Double>(numCol)
          ..[0] = 4.0
          ..[1] = 7.0;

        final rowLower = arena<ffi.Double>(numRow)
          ..[0] = 5.0
          ..[1] = 6.0;
        final rowUpper = arena<ffi.Double>(numRow)
          ..[0] = double.infinity
          ..[1] = double.infinity;

        final aStart = arena<HighsInt>(numCol)
          ..[0] = 0
          ..[1] = 2;
        final aIndex = arena<HighsInt>(numNz)
          ..[0] = 0
          ..[1] = 1
          ..[2] = 0
          ..[3] = 1;
        final aValue = arena<ffi.Double>(numNz)
          ..[0] = 1.0
          ..[1] = 3.0
          ..[2] = 2.0
          ..[3] = 2.0;

        final integrality = arena<HighsInt>(numCol)
          ..[0] = kHighsVarTypeInteger
          ..[1] = kHighsVarTypeInteger;

        final colValue = arena<ffi.Double>(numCol);
        final rowValue = arena<ffi.Double>(numRow);
        final modelStatus = arena<HighsInt>();

        final status = Highs_mipCall(
          numCol,
          numRow,
          numNz,
          kHighsMatrixFormatColwise,
          kHighsObjSenseMinimize,
          0.0,
          colCost,
          colLower,
          colUpper,
          rowLower,
          rowUpper,
          aStart,
          aIndex,
          aValue,
          integrality,
          colValue,
          rowValue,
          modelStatus,
        );

        expect(status, equals(kHighsStatusOk));
        expect(modelStatus.value, equals(kHighsModelStatusOptimal));
        expect(colValue[0], closeTo(1.0, 1e-6));
        expect(colValue[1], closeTo(2.0, 1e-6));
      });
    });

    test('solves QP with one-shot Highs_qpCall', () {
      // min  1/2 x' [4 1; 1 2] x + [1 1]' x
      // s.t. x0 + x1 = 1
      //      0 <= x0 <= 0.7
      //      0 <= x1 <= 0.7
      //
      // Expected:
      //   status: optimal
      //   x* = [0.3, 0.7], obj* = 1.88
      using((arena) {
        const numCol = 2;
        const numRow = 1;
        const numNz = 2;
        const qNumNz = 3;

        final colCost = arena<ffi.Double>(numCol)
          ..[0] = 1.0
          ..[1] = 1.0;
        final colLower = arena<ffi.Double>(numCol)
          ..[0] = 0.0
          ..[1] = 0.0;
        final colUpper = arena<ffi.Double>(numCol)
          ..[0] = 0.7
          ..[1] = 0.7;

        final rowLower = arena<ffi.Double>(numRow)..[0] = 1.0;
        final rowUpper = arena<ffi.Double>(numRow)..[0] = 1.0;

        final aStart = arena<HighsInt>(numCol)
          ..[0] = 0
          ..[1] = 1;
        final aIndex = arena<HighsInt>(numNz)
          ..[0] = 0
          ..[1] = 0;
        final aValue = arena<ffi.Double>(numNz)
          ..[0] = 1.0
          ..[1] = 1.0;

        // Lower triangular CSC of Q = [4 1; 1 2].
        final qStart = arena<HighsInt>(numCol)
          ..[0] = 0
          ..[1] = 2;
        final qIndex = arena<HighsInt>(qNumNz)
          ..[0] = 0
          ..[1] = 1
          ..[2] = 1;
        final qValue = arena<ffi.Double>(qNumNz)
          ..[0] = 4.0
          ..[1] = 1.0
          ..[2] = 2.0;

        final colValue = arena<ffi.Double>(numCol);
        final colDual = arena<ffi.Double>(numCol);
        final rowValue = arena<ffi.Double>(numRow);
        final rowDual = arena<ffi.Double>(numRow);
        final colBasisStatus = arena<HighsInt>(numCol);
        final rowBasisStatus = arena<HighsInt>(numRow);
        final modelStatus = arena<HighsInt>();

        final status = Highs_qpCall(
          numCol,
          numRow,
          numNz,
          qNumNz,
          kHighsMatrixFormatColwise,
          kHighsHessianFormatTriangular,
          kHighsObjSenseMinimize,
          0.0,
          colCost,
          colLower,
          colUpper,
          rowLower,
          rowUpper,
          aStart,
          aIndex,
          aValue,
          qStart,
          qIndex,
          qValue,
          colValue,
          colDual,
          rowValue,
          rowDual,
          colBasisStatus,
          rowBasisStatus,
          modelStatus,
        );

        expect(status, equals(kHighsStatusOk));
        expect(modelStatus.value, equals(kHighsModelStatusOptimal));
        expect(colValue[0], closeTo(0.3, 1e-6));
        expect(colValue[1], closeTo(0.7, 1e-6));
        expect(rowValue[0], closeTo(1.0, 1e-6));
      });
    });
  });
}
