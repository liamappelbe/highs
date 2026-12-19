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

typedef _SampleLp = ({
  int numCol,
  int numRow,
  int numNz,
  ffi.Pointer<ffi.Double> colCost,
  ffi.Pointer<ffi.Double> colLower,
  ffi.Pointer<ffi.Double> colUpper,
  ffi.Pointer<ffi.Double> rowLower,
  ffi.Pointer<ffi.Double> rowUpper,
  ffi.Pointer<HighsInt> aStart,
  ffi.Pointer<HighsInt> aIndex,
  ffi.Pointer<ffi.Double> aValue,
});

// min  x0 + x1
// s.t. x1 <= 7
//      5 <= x0 + 2*x1 <= 15
//      6 <= 3*x0 + 2*x1
//      0 <= x0 <= 4
//      1 <= x1
// Expected: optimal, x* = [0.5, 2.25], obj* = 2.75.
_SampleLp _allocSampleLp(Arena arena) => (
  numCol: 2,
  numRow: 3,
  numNz: 5,
  colCost: copyDoubleList(arena, [1.0, 1.0]),
  colLower: copyDoubleList(arena, [0.0, 1.0]),
  colUpper: copyDoubleList(arena, [4.0, double.infinity]),
  rowLower: copyDoubleList(arena, [double.negativeInfinity, 5.0, 6.0]),
  rowUpper: copyDoubleList(arena, [7.0, 15.0, double.infinity]),
  aStart: copyIntList(arena, [0, 2]),
  aIndex: copyIntList(arena, [1, 2, 0, 1, 2]),
  aValue: copyDoubleList(arena, [1.0, 3.0, 1.0, 2.0, 2.0]),
);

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
      using((arena) {
        final lp = _allocSampleLp(arena);
        final colValue = arena<ffi.Double>(lp.numCol);
        final colDual = arena<ffi.Double>(lp.numCol);
        final rowValue = arena<ffi.Double>(lp.numRow);
        final rowDual = arena<ffi.Double>(lp.numRow);
        final colBasisStatus = arena<HighsInt>(lp.numCol);
        final rowBasisStatus = arena<HighsInt>(lp.numRow);
        final modelStatus = arena<HighsInt>();

        final status = Highs_lpCall(
          lp.numCol,
          lp.numRow,
          lp.numNz,
          kHighsMatrixFormatColwise,
          kHighsObjSenseMinimize,
          0.0,
          lp.colCost,
          lp.colLower,
          lp.colUpper,
          lp.rowLower,
          lp.rowUpper,
          lp.aStart,
          lp.aIndex,
          lp.aValue,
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
        final lp = _allocSampleLp(arena);
        final highs = Highs_create();
        expect(highs.address, isNonZero);

        try {
          final outputFlag = toNativeCString(arena, 'output_flag');
          expect(
            Highs_setBoolOptionValue(highs, outputFlag, 0),
            equals(kHighsStatusOk),
          );

          expect(
            Highs_passLp(
              highs,
              lp.numCol,
              lp.numRow,
              lp.numNz,
              kHighsMatrixFormatColwise,
              kHighsObjSenseMinimize,
              0.0,
              lp.colCost,
              lp.colLower,
              lp.colUpper,
              lp.rowLower,
              lp.rowUpper,
              lp.aStart,
              lp.aIndex,
              lp.aValue,
            ),
            equals(kHighsStatusOk),
          );

          expect(Highs_run(highs), equals(kHighsStatusOk));
          expect(Highs_getModelStatus(highs), equals(kHighsModelStatusOptimal));
          expect(Highs_getObjectiveValue(highs), closeTo(2.75, 1e-6));

          final colValue = arena<ffi.Double>(lp.numCol);
          final colDual = arena<ffi.Double>(lp.numCol);
          final rowValue = arena<ffi.Double>(lp.numRow);
          final rowDual = arena<ffi.Double>(lp.numRow);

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
      // Expected: optimal, x* = [1, 2], obj* = 8.
      using((arena) {
        const numCol = 2;
        const numRow = 2;
        const numNz = 4;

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
          copyDoubleList(arena, [2.0, 3.0]),
          copyDoubleList(arena, [0.0, 1.0]),
          copyDoubleList(arena, [4.0, 7.0]),
          copyDoubleList(arena, [5.0, 6.0]),
          copyDoubleList(arena, [double.infinity, double.infinity]),
          copyIntList(arena, [0, 2]),
          copyIntList(arena, [0, 1, 0, 1]),
          copyDoubleList(arena, [1.0, 3.0, 2.0, 2.0]),
          copyIntList(arena, [kHighsVarTypeInteger, kHighsVarTypeInteger]),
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
      // s.t. x0 + x1 = 1, 0 <= x0 <= 0.7, 0 <= x1 <= 0.7
      // Expected: optimal, x* = [0.3, 0.7], obj* = 1.88.
      using((arena) {
        const numCol = 2;
        const numRow = 1;
        const numNz = 2;
        const qNumNz = 3;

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
          copyDoubleList(arena, [1.0, 1.0]),
          copyDoubleList(arena, [0.0, 0.0]),
          copyDoubleList(arena, [0.7, 0.7]),
          copyDoubleList(arena, [1.0]),
          copyDoubleList(arena, [1.0]),
          copyIntList(arena, [0, 1]),
          copyIntList(arena, [0, 0]),
          copyDoubleList(arena, [1.0, 1.0]),
          copyIntList(arena, [0, 2]),
          copyIntList(arena, [0, 1, 1]),
          copyDoubleList(arena, [4.0, 1.0, 2.0]),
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
