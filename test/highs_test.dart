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

import 'package:highs/highs.dart';
import 'package:test/test.dart';

Highs _createHighs({bool silent = false}) {
  final highs = Highs();
  addTearDown(highs.dispose);
  if (silent) {
    highs.options.outputFlag = false;
  }
  return highs;
}

void main() {
  group('Highs', () {
    test('version returns expected HiGHS version', () {
      expect(Highs.version, equals('1.16.1'));
    });

    test('lifecycle and initial state', () {
      final highs = Highs();
      try {
        expect(highs.isDisposed, isFalse);
        expect(highs.pointer, isNot(equals(ffi.nullptr)));
        expect(highs.infinity, equals(double.infinity));
        expect(highs.infinity, greaterThan(0));
        expect(highs.runTime, greaterThanOrEqualTo(0));
        expect(highs.numCol, equals(0));
        expect(highs.numRow, equals(0));
        expect(highs.numNz, equals(0));
        expect(highs.modelStatus, equals(HighsModelStatus.notSet));
        expect(
          highs.info.primalSolutionStatus,
          equals(HighsSolutionStatus.none),
        );
        expect(highs.info.dualSolutionStatus, equals(HighsSolutionStatus.none));

        highs.clear();
        highs.clearModel();
        highs.clearSolver();
      } finally {
        highs.dispose();
      }
      expect(highs.isDisposed, isTrue);
    });

    test('dispose is idempotent and prevents use after free', () {
      final highs = Highs();
      expect(highs.isDisposed, isFalse);

      highs.dispose();
      expect(highs.isDisposed, isTrue);

      // Safe to dispose multiple times.
      highs.dispose();
      expect(highs.isDisposed, isTrue);

      expect(() => highs.pointer, throwsStateError);
      expect(() => highs.clear(), throwsStateError);
      expect(() => highs.clearModel(), throwsStateError);
      expect(() => highs.clearSolver(), throwsStateError);
      expect(() => highs.infinity, throwsStateError);
      expect(() => highs.runTime, throwsStateError);
      expect(() => highs.numCol, throwsStateError);
      expect(() => highs.numRow, throwsStateError);
      expect(() => highs.numNz, throwsStateError);
      expect(() => highs.options.outputFlag, throwsStateError);
      expect(() => highs.options.outputFlag = false, throwsStateError);
      expect(() => highs.options.simplexIterationLimit, throwsStateError);
      expect(() => highs.options.simplexIterationLimit = 100, throwsStateError);
      expect(() => highs.options.timeLimit, throwsStateError);
      expect(() => highs.options.timeLimit = 10.0, throwsStateError);
      expect(() => highs.options.presolve, throwsStateError);
      expect(() => highs.options.presolve = 'off', throwsStateError);
      expect(() => highs.options.advanced.timelessLog, throwsStateError);
      expect(() => highs.options.advanced.timelessLog = true, throwsStateError);
      expect(() => highs.options.advanced.highsDebugLevel, throwsStateError);
      expect(
        () => highs.options.advanced.highsDebugLevel = 1,
        throwsStateError,
      );
      expect(() => highs.options.advanced.logGithash, throwsStateError);
      expect(() => highs.options.advanced.logGithash = false, throwsStateError);
      expect(() => highs.options.reset(), throwsStateError);
      final emptyMatrix = Matrix.zeros(0, 0);
      expect(
        () => highs.passLp(
          colCost: const [],
          colLower: const [],
          colUpper: const [],
          rowLower: const [],
          rowUpper: const [],
          a: emptyMatrix,
        ),
        throwsStateError,
      );
      expect(
        () => highs.passMip(
          colCost: const [],
          colLower: const [],
          colUpper: const [],
          rowLower: const [],
          rowUpper: const [],
          a: emptyMatrix,
          integrality: const [],
        ),
        throwsStateError,
      );
      expect(() => highs.addVar(lower: 0.0, upper: 1.0), throwsStateError);
      expect(
        () => highs.addVars(lower: const [], upper: const []),
        throwsStateError,
      );
      expect(
        () => highs.addCol(cost: 0.0, lower: 0.0, upper: 1.0),
        throwsStateError,
      );
      expect(
        () => highs.addCols(cost: const [], lower: const [], upper: const []),
        throwsStateError,
      );
      expect(() => highs.addRow(lower: 0.0, upper: 1.0), throwsStateError);
      expect(
        () => highs.addRows(lower: const [], upper: const []),
        throwsStateError,
      );
      expect(() => highs.run(), throwsStateError);
      expect(() => highs.modelStatus, throwsStateError);
      expect(() => highs.objectiveValue, throwsStateError);
      expect(() => highs.solution, throwsStateError);
      expect(() => highs.info.simplexIterationCount, throwsStateError);
      expect(() => highs.info.mipGap, throwsStateError);
      expect(() => highs.info.mipNodeCount, throwsStateError);
    });

    group('options', () {
      test('round-trips bool, int, double, and string options', () {
        final highs = _createHighs();
        final options = highs.options;

        // Bool option.
        expect(options.outputFlag, isTrue);
        options.outputFlag = false;
        expect(options.outputFlag, isFalse);
        options.outputFlag = true;
        expect(options.outputFlag, isTrue);

        // Int option.
        options.simplexIterationLimit = 1234;
        expect(options.simplexIterationLimit, equals(1234));

        // Double options.
        options.timeLimit = 42.5;
        expect(options.timeLimit, equals(42.5));
        options.mipRelGap = 0.05;
        expect(options.mipRelGap, equals(0.05));

        // String option.
        options.presolve = 'off';
        expect(options.presolve, equals('off'));
        options.presolve = 'on';
        expect(options.presolve, equals('on'));
      });

      test('round-trips advanced options before and after '
          'num_user_settable_options_', () {
        final highs = _createHighs(silent: true);
        final advanced = highs.options.advanced;

        // Before num_user_settable_options_ (bool, int, double, string).
        expect(advanced.timelessLog, isFalse);
        advanced.timelessLog = true;
        expect(advanced.timelessLog, isTrue);

        expect(advanced.highsDebugLevel, equals(0));
        advanced.highsDebugLevel = 2;
        expect(advanced.highsDebugLevel, equals(2));

        advanced.icrashStartingWeight = 0.05;
        expect(advanced.icrashStartingWeight, equals(0.05));

        advanced.icrashStrategy = 'penalty';
        expect(advanced.icrashStrategy, equals('penalty'));

        // After num_user_settable_options_ (bool, int, double).
        expect(advanced.logGithash, isTrue);
        advanced.logGithash = false;
        expect(advanced.logGithash, isFalse);

        expect(advanced.logDevLevel, equals(0));
        advanced.logDevLevel = 1;
        expect(advanced.logDevLevel, equals(1));

        advanced.centringRatioTolerance = 250.0;
        expect(advanced.centringRatioTolerance, equals(250.0));

        // Validation still applies to advanced options.
        expect(
          () => advanced.highsDebugLevel = -1,
          throwsA(isA<HighsException>()),
        );
      });

      test(
        'reset restores modified standard and advanced options to defaults',
        () {
          final highs = _createHighs();
          final options = highs.options;
          final advanced = options.advanced;
          final defaultOutputFlag = options.outputFlag;
          final defaultIterLimit = options.simplexIterationLimit;
          final defaultTimeLimit = options.timeLimit;
          final defaultPresolve = options.presolve;
          final defaultTimelessLog = advanced.timelessLog;
          final defaultDebugLevel = advanced.highsDebugLevel;
          final defaultLogGithash = advanced.logGithash;
          final defaultCentringRatio = advanced.centringRatioTolerance;

          options.outputFlag = !defaultOutputFlag;
          options.simplexIterationLimit = 50;
          options.timeLimit = 12.5;
          options.presolve = 'off';
          advanced.timelessLog = !defaultTimelessLog;
          advanced.highsDebugLevel = 2;
          advanced.logGithash = !defaultLogGithash;
          advanced.centringRatioTolerance = 250.0;

          options.reset();

          expect(options.outputFlag, equals(defaultOutputFlag));
          expect(options.simplexIterationLimit, equals(defaultIterLimit));
          expect(options.timeLimit, equals(defaultTimeLimit));
          expect(options.presolve, equals(defaultPresolve));
          expect(advanced.timelessLog, equals(defaultTimelessLog));
          expect(advanced.highsDebugLevel, equals(defaultDebugLevel));
          expect(advanced.logGithash, equals(defaultLogGithash));
          expect(advanced.centringRatioTolerance, equals(defaultCentringRatio));
        },
      );

      test('rejects invalid values with HighsException', () {
        final highs = _createHighs(silent: true);
        final options = highs.options;

        expect(
          () => options.simplexIterationLimit = -1,
          throwsA(isA<HighsException>()),
        );
        expect(() => options.timeLimit = -1.0, throwsA(isA<HighsException>()));
        expect(
          () => options.presolve = 'invalid',
          throwsA(isA<HighsException>()),
        );
      });

      test('validates option safety limits', () {
        final highs = _createHighs(silent: true);
        final options = highs.options;

        // 511-byte UTF-8 string option fits; 512-byte exceeds buffer limit.
        final maxLen = 'a' * (kHighsMaximumStringLength - 1);
        options.logFile = maxLen;
        expect(options.logFile, equals(maxLen));
        expect(() => options.logFile = '${maxLen}a', throwsArgumentError);
        // Multi-byte UTF-8 exceeding 511 bytes even though length < 511.
        expect(() => options.logFile = '€' * 171, throwsArgumentError);

        // Embedded NUL in string option value.
        expect(() => options.logFile = 'foo\u0000bar', throwsArgumentError);
        expect(() => options.presolve = 'off\u0000junk', throwsArgumentError);

        // 32-bit HighsInt overflow.
        expect(
          () => options.simplexIterationLimit = 0x80000000,
          throwsRangeError,
        );
        expect(
          () => options.simplexIterationLimit = -0x80000001,
          throwsRangeError,
        );
        expect(() => options.simplexIterationLimit = 1 << 32, throwsRangeError);
        expect(
          () => options.simplexIterationLimit = -(1 << 32),
          throwsRangeError,
        );

        // NaN double option.
        expect(() => options.timeLimit = double.nan, throwsArgumentError);
      });
    });

    group('LP and MIP solving', () {
      test(
        'solution throws HighsException before run and after clearSolver',
        () {
          final highs = _createHighs(silent: true);
          expect(() => highs.solution, throwsA(isA<HighsException>()));

          highs.passLp(
            colCost: [1.0],
            colLower: [0.0],
            colUpper: [1.0],
            rowLower: const [],
            rowUpper: const [],
            a: Matrix.zeros(0, 1),
          );
          expect(() => highs.solution, throwsA(isA<HighsException>()));

          highs.run();
          expect(highs.solution.colValue, equals([0.0]));

          highs.clearSolver();
          expect(() => highs.solution, throwsA(isA<HighsException>()));
        },
      );

      test('solves LP minimization with CSC matrix', () {
        final highs = _createHighs(silent: true);

        // minimize x0 + 2*x1
        // s.t.     x0 + x1 >= 3
        //        2*x0 + x1 >= 4
        //          x0 >= 0, x1 >= 0
        final a = Matrix.fromDense([
          [1.0, 1.0],
          [2.0, 1.0],
        ], format: HighsMatrixFormat.colwise);

        highs.passLp(
          colCost: [1.0, 2.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [3.0, 4.0],
          rowUpper: [double.infinity, double.infinity],
          a: a,
        );

        expect(highs.numCol, equals(2));
        expect(highs.numRow, equals(2));
        expect(highs.numNz, equals(4));

        final status = highs.run();
        expect(status, equals(HighsModelStatus.optimal));
        expect(highs.modelStatus, equals(HighsModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(3.0, 1e-6));

        final sol = highs.solution;
        expect(sol.colValue, hasLength(2));
        expect(sol.colValue[0], closeTo(3.0, 1e-6));
        expect(sol.colValue[1], closeTo(0.0, 1e-6));

        expect(sol.rowValue, hasLength(2));
        expect(sol.rowValue[0], closeTo(3.0, 1e-6));
        expect(sol.rowValue[1], closeTo(6.0, 1e-6));

        expect(sol.colDual, isNotNull);
        expect(sol.colDual!, hasLength(2));
        expect(sol.colDual![0], closeTo(0.0, 1e-6));
        expect(sol.colDual![1], closeTo(1.0, 1e-6));

        expect(sol.rowDual, isNotNull);
        expect(sol.rowDual!, hasLength(2));
        expect(sol.rowDual![0], closeTo(1.0, 1e-6));
        expect(sol.rowDual![1], closeTo(0.0, 1e-6));

        final info = highs.info;
        expect(info.simplexIterationCount, greaterThanOrEqualTo(0));
        expect(info.primalSolutionStatus, equals(HighsSolutionStatus.feasible));
        expect(info.dualSolutionStatus, equals(HighsSolutionStatus.feasible));
        expect(info.objectiveFunctionValue, closeTo(3.0, 1e-6));
      });

      test('solves LP maximization with offset and CSR matrix', () {
        final highs = _createHighs(silent: true);

        // maximize 3*x0 + 2*x1 + 10
        // s.t.     x0 + x1 <= 4
        //        2*x0 + x1 <= 6
        //          x0 >= 0, x1 >= 0
        final a = Matrix.fromDense([
          [1.0, 1.0],
          [2.0, 1.0],
        ], format: HighsMatrixFormat.rowwise);

        highs.passLp(
          colCost: [3.0, 2.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [-double.infinity, -double.infinity],
          rowUpper: [4.0, 6.0],
          a: a,
          sense: HighsObjSense.maximize,
          offset: 10.0,
        );

        final status = highs.run();
        expect(status, equals(HighsModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(20.0, 1e-6));

        final sol = highs.solution;
        expect(sol.colValue[0], closeTo(2.0, 1e-6));
        expect(sol.colValue[1], closeTo(2.0, 1e-6));
        expect(sol.rowValue[0], closeTo(4.0, 1e-6));
        expect(sol.rowValue[1], closeTo(6.0, 1e-6));
      });

      test('detects infeasible LP', () {
        final highs = _createHighs(silent: true);

        // minimize x0 s.t. x0 >= 5, 0 <= x0 <= 2
        final a = Matrix.fromDense([
          [1.0],
        ]);
        highs.passLp(
          colCost: [1.0],
          colLower: [0.0],
          colUpper: [2.0],
          rowLower: [5.0],
          rowUpper: [double.infinity],
          a: a,
        );

        final status = highs.run();
        expect(status, equals(HighsModelStatus.infeasible));
        expect(highs.modelStatus, equals(HighsModelStatus.infeasible));
      });

      test('detects unbounded LP', () {
        final highs = _createHighs(silent: true);

        // minimize -x0 s.t. x0 >= 0
        final a = Matrix.zeros(0, 1);
        highs.passLp(
          colCost: [-1.0],
          colLower: [0.0],
          colUpper: [double.infinity],
          rowLower: const [],
          rowUpper: const [],
          a: a,
        );

        final status = highs.run();
        expect(
          status,
          anyOf(
            equals(HighsModelStatus.unbounded),
            equals(HighsModelStatus.unboundedOrInfeasible),
          ),
        );
      });

      test('solves pure integer MIP with null duals and queries MIP info', () {
        final highs = _createHighs(silent: true);

        // maximize 5*x0 + 4*x1
        // s.t.     x0 + x1 <= 5
        //       10*x0 + 6*x1 <= 45
        //       x0, x1 >= 0 integer
        final a = Matrix.fromDense([
          [1.0, 1.0],
          [10.0, 6.0],
        ]);

        highs.passMip(
          colCost: [5.0, 4.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [-double.infinity, -double.infinity],
          rowUpper: [5.0, 45.0],
          a: a,
          integrality: [HighsVarType.integer, HighsVarType.integer],
          sense: HighsObjSense.maximize,
        );

        final status = highs.run();
        expect(status, equals(HighsModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(23.0, 1e-6));

        final sol = highs.solution;
        expect(sol.colValue[0], closeTo(3.0, 1e-6));
        expect(sol.colValue[1], closeTo(2.0, 1e-6));
        expect(sol.colDual, isNull);
        expect(sol.rowDual, isNull);

        final info = highs.info;
        expect(info.primalSolutionStatus, equals(HighsSolutionStatus.feasible));
        expect(info.dualSolutionStatus, equals(HighsSolutionStatus.none));
        expect(info.mipNodeCount, greaterThanOrEqualTo(0));
        expect(info.mipGap, closeTo(0.0, 1e-6));
        expect(info.mipDualBound, closeTo(23.0, 1e-6));
      });

      test('solves mixed continuous and integer MIP', () {
        final highs = _createHighs(silent: true);

        // minimize x0 + x1
        // s.t.     x0 + x1 >= 2.5
        //          0 <= x0 <= 2 (integer)
        //          0 <= x1 <= 1 (continuous)
        final a = Matrix.fromDense([
          [1.0, 1.0],
        ]);

        highs.passMip(
          colCost: [1.0, 1.0],
          colLower: [0.0, 0.0],
          colUpper: [2.0, 1.0],
          rowLower: [2.5],
          rowUpper: [double.infinity],
          a: a,
          integrality: [HighsVarType.integer, HighsVarType.continuous],
        );

        final status = highs.run();
        expect(status, equals(HighsModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(2.5, 1e-6));

        final sol = highs.solution;
        expect(sol.colValue[0], closeTo(2.0, 1e-6));
        expect(sol.colValue[1], closeTo(0.5, 1e-6));
        expect(sol.colDual, isNull);
        expect(sol.rowDual, isNull);
      });

      test('handles empty 0x0 LP and implicitInteger MIP variable', () {
        final highs = _createHighs(silent: true);

        highs.passLp(
          colCost: const [],
          colLower: const [],
          colUpper: const [],
          rowLower: const [],
          rowUpper: const [],
          a: Matrix.zeros(0, 0),
          offset: 7.5,
        );
        expect(highs.numCol, equals(0));
        expect(highs.numRow, equals(0));
        expect(highs.run(), equals(HighsModelStatus.modelEmpty));

        highs.clearModel();
        highs.passMip(
          colCost: [1.0],
          colLower: [0.0],
          colUpper: [5.0],
          rowLower: [2.0],
          rowUpper: [double.infinity],
          a: Matrix.fromDense([
            [1.0],
          ]),
          integrality: [HighsVarType.implicitInteger],
        );
        expect(highs.run(), equals(HighsModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(2.0, 1e-6));
        expect(highs.solution.colValue, equals([2.0]));
      });

      test('validates dimensions, NaN vectors, and non-finite offset', () {
        final highs = _createHighs(silent: true);
        final a = Matrix.zeros(2, 3);

        void expectBadLp({
          List<double> colCost = const [1.0, 2.0, 3.0],
          List<double> colLower = const [0.0, 0.0, 0.0],
          List<double> colUpper = const [1.0, 1.0, 1.0],
          List<double> rowLower = const [0.0, 0.0],
          List<double> rowUpper = const [1.0, 1.0],
          double offset = 0.0,
        }) {
          expect(
            () => highs.passLp(
              colCost: colCost,
              colLower: colLower,
              colUpper: colUpper,
              rowLower: rowLower,
              rowUpper: rowUpper,
              a: a,
              offset: offset,
            ),
            throwsArgumentError,
          );
        }

        // Dimension mismatches.
        expectBadLp(colCost: [1.0, 2.0]);
        expectBadLp(colLower: [0.0, 0.0]);
        expectBadLp(colUpper: [1.0, 1.0]);
        expectBadLp(rowLower: [0.0]);
        expectBadLp(rowUpper: [1.0]);
        expect(
          () => highs.passMip(
            colCost: const [1.0, 2.0, 3.0],
            colLower: const [0.0, 0.0, 0.0],
            colUpper: const [1.0, 1.0, 1.0],
            rowLower: const [0.0, 0.0],
            rowUpper: const [1.0, 1.0],
            a: a,
            integrality: [HighsVarType.integer, HighsVarType.continuous],
          ),
          throwsArgumentError,
        );

        // NaN entries in LP vectors.
        expectBadLp(colCost: [1.0, double.nan, 3.0]);
        expectBadLp(colLower: [0.0, double.nan, 0.0]);
        expectBadLp(colUpper: [1.0, 1.0, double.nan]);
        expectBadLp(rowLower: [double.nan, 0.0]);
        expectBadLp(rowUpper: [1.0, double.nan]);

        // Non-finite offset.
        expectBadLp(offset: double.nan);
        expectBadLp(offset: double.infinity);
        expectBadLp(offset: double.negativeInfinity);
      });
    });

    group('incremental model building', () {
      void expectOptimal(
        Highs highs,
        double expectedObj,
        List<double> expectedColValue,
      ) {
        expect(highs.run(), equals(HighsModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(expectedObj, 1e-6));
        final sol = highs.solution;
        expect(sol.colValue, hasLength(expectedColValue.length));
        for (var i = 0; i < expectedColValue.length; i++) {
          expect(sol.colValue[i], closeTo(expectedColValue[i], 1e-6));
        }
      }

      test(
        'addVar and addVars add zero-cost variables and handle empty lists',
        () {
          final highs = _createHighs(silent: true);

          highs.addVars(lower: const [], upper: const []);
          expect(highs.numCol, equals(0));

          final x0 = highs.addVar(lower: 2.0, upper: double.infinity);
          expect(x0, equals(0));
          expect(highs.numCol, equals(1));

          highs.addVars(lower: [1.0, 0.0], upper: [5.0, double.infinity]);
          expect(highs.numCol, equals(3));

          // Add row x0 + x1 + x2 >= 10 using default upper infinity.
          final r0 = highs.addRow(
            lower: 10.0,
            indices: [x0, 1, 2],
            values: [1.0, 1.0, 1.0],
          );
          expect(r0, equals(0));
          expect(highs.numRow, equals(1));
          expect(highs.numNz, equals(3));

          expect(highs.run(), equals(HighsModelStatus.optimal));
          expect(highs.objectiveValue, closeTo(0.0, 1e-6));
          final sol = highs.solution;
          expect(sol.colValue[0], greaterThanOrEqualTo(2.0 - 1e-6));
          expect(sol.colValue[1], inInclusiveRange(1.0 - 1e-6, 5.0 + 1e-6));
          expect(sol.colValue[2], greaterThanOrEqualTo(-1e-6));
          expect(sol.rowValue[0], greaterThanOrEqualTo(10.0 - 1e-6));
        },
      );

      test(
        'builds LP row-wise with addCol (empty) then addRow (populated)',
        () {
          final highs = _createHighs(silent: true);

          // minimize x0 + 2*x1
          // s.t.     x0 + x1 >= 3
          //        2*x0 + x1 >= 4
          //          x0 >= 0, x1 >= 0
          final x0 = highs.addCol(
            cost: 1.0,
            lower: 0.0,
            upper: double.infinity,
          );
          final x1 = highs.addCol(
            cost: 2.0,
            lower: 0.0,
            upper: double.infinity,
          );
          expect(x0, equals(0));
          expect(x1, equals(1));
          expect(highs.numCol, equals(2));
          expect(highs.numRow, equals(0));
          expect(highs.numNz, equals(0));

          final r0 = highs.addRow(
            lower: 3.0,
            indices: [x0, x1],
            values: [1.0, 1.0],
          );
          final r1 = highs.addRow(
            lower: 4.0,
            indices: [x0, x1],
            values: [2.0, 1.0],
          );
          expect(r0, equals(0));
          expect(r1, equals(1));
          expect(highs.numRow, equals(2));
          expect(highs.numNz, equals(4));

          expectOptimal(highs, 3.0, [3.0, 0.0]);
        },
      );

      test(
        'builds LP column-wise with addRow (empty) then addCol (populated)',
        () {
          final highs = _createHighs(silent: true);

          // minimize 2*x0 + 3*x1
          // s.t.     x0 + 2*x1 >= 4
          //        2*x0 +   x1 >= 5
          //          x0 >= 0, x1 >= 0
          // Optimal at intersection: x0 = 2, x1 = 1, obj = 7.
          final r0 = highs.addRow(lower: 4.0);
          final r1 = highs.addRow(lower: 5.0);
          expect(r0, equals(0));
          expect(r1, equals(1));
          expect(highs.numRow, equals(2));
          expect(highs.numNz, equals(0));

          final x0 = highs.addCol(
            cost: 2.0,
            lower: 0.0,
            upper: double.infinity,
            indices: [r0, r1],
            values: [1.0, 2.0],
          );
          final x1 = highs.addCol(
            cost: 3.0,
            lower: 0.0,
            upper: double.infinity,
            indices: [r0, r1],
            values: [2.0, 1.0],
          );
          expect(x0, equals(0));
          expect(x1, equals(1));
          expect(highs.numCol, equals(2));
          expect(highs.numNz, equals(4));

          expectOptimal(highs, 7.0, [2.0, 1.0]);
        },
      );

      test(
        'addCols supports null, zero-nnz, populated CSC, and empty lists',
        () {
          final highs = _createHighs(silent: true);

          // Empty batch and zero-row matrix on 0-row model.
          highs.addCols(cost: const [], lower: const [], upper: const []);
          expect(highs.numCol, equals(0));

          highs.addCols(
            cost: [0.0],
            lower: [0.0],
            upper: [0.0],
            a: Matrix.zeros(0, 1),
          );
          expect(highs.numCol, equals(1));
          highs.clearModel();

          // Add empty rows first, then populated colwise batch.
          highs.addRows(
            lower: [4.0, 5.0],
            upper: [double.infinity, double.infinity],
          );
          expect(highs.numRow, equals(2));

          highs.addCols(
            cost: [2.0, 3.0],
            lower: [0.0, 0.0],
            upper: [double.infinity, double.infinity],
            a: Matrix.fromDense([
              [1.0, 2.0],
              [2.0, 1.0],
            ], format: HighsMatrixFormat.colwise),
          );
          expect(highs.numCol, equals(2));
          expect(highs.numNz, equals(4));

          // Add a zero-nnz colwise matrix batch and a null-matrix batch.
          highs.addCols(
            cost: [10.0],
            lower: [1.0],
            upper: [2.0],
            a: Matrix.zeros(2, 1, format: HighsMatrixFormat.colwise),
          );
          highs.addCols(cost: [5.0], lower: [0.0], upper: [1.0]);
          expect(highs.numCol, equals(4));
          expect(highs.numNz, equals(4));

          // Empty batch with matching 2x0 matrix.
          highs.addCols(
            cost: const [],
            lower: const [],
            upper: const [],
            a: Matrix.zeros(2, 0, format: HighsMatrixFormat.colwise),
          );
          expect(highs.numCol, equals(4));

          // x0=2, x1=1 (cost 7), x2=1 (cost 10), x3=0 (cost 0) -> obj = 17.
          expectOptimal(highs, 17.0, [2.0, 1.0, 1.0, 0.0]);
        },
      );

      test(
        'addRows supports null, zero-nnz, populated CSR, and empty lists',
        () {
          final highs = _createHighs(silent: true);

          // Empty batch and zero-col matrix on 0-col model.
          highs.addRows(lower: const [], upper: const []);
          expect(highs.numRow, equals(0));

          highs.addRows(
            lower: [-double.infinity],
            upper: [double.infinity],
            a: Matrix.zeros(1, 0, format: HighsMatrixFormat.rowwise),
          );
          expect(highs.numRow, equals(1));
          highs.clearModel();

          highs.addCols(
            cost: [1.0, 2.0],
            lower: [0.0, 0.0],
            upper: [double.infinity, double.infinity],
          );

          // Populated rowwise batch.
          highs.addRows(
            lower: [3.0, 4.0],
            upper: [double.infinity, double.infinity],
            a: Matrix.fromDense([
              [1.0, 1.0],
              [2.0, 1.0],
            ], format: HighsMatrixFormat.rowwise),
          );
          // Zero-nnz rowwise batch (0 <= 0 <= 1) and null-matrix batch.
          highs.addRows(
            lower: [0.0],
            upper: [1.0],
            a: Matrix.zeros(1, 2, format: HighsMatrixFormat.rowwise),
          );
          highs.addRows(lower: [-double.infinity], upper: [double.infinity]);
          // Empty batch with matching 0x2 matrix.
          highs.addRows(
            lower: const [],
            upper: const [],
            a: Matrix.zeros(0, 2, format: HighsMatrixFormat.rowwise),
          );

          expect(highs.numRow, equals(4));
          expect(highs.numNz, equals(4));

          expectOptimal(highs, 3.0, [3.0, 0.0]);
        },
      );

      test('handles kHighsStatusWarning for tiny matrix coefficient', () {
        final highs = _createHighs(silent: true);
        final x0 = highs.addCol(cost: 1.0, lower: 0.0, upper: 10.0);

        // HiGHS treats entries <= small_matrix_value (default 1e-9) as zero
        // with kHighsStatusWarning, which must not throw.
        final r0 = highs.addRow(upper: 5.0, indices: [x0], values: [1e-12]);
        expect(r0, equals(0));
        expect(highs.numRow, equals(1));
        expect(highs.numNz, equals(0));
      });

      test('validates arguments, index bounds, and HiGHS bound errors', () {
        // Out-of-range indices on an empty 0-row / 0-col model.
        final empty = _createHighs(silent: true);
        expect(
          () => empty.addCol(
            cost: 1.0,
            lower: 0.0,
            upper: 1.0,
            indices: [0],
            values: [1.0],
          ),
          throwsRangeError,
        );
        expect(
          () => empty.addRow(lower: 0.0, indices: [0], values: [1.0]),
          throwsRangeError,
        );

        final highs = _createHighs(silent: true);
        highs.addCols(cost: [1.0, 1.0], lower: [0.0, 0.0], upper: [10.0, 10.0]);
        highs.addRows(lower: [0.0], upper: [10.0]);
        // Model currently has 2 cols, 1 row.

        void expectBadCol({
          double cost = 1.0,
          double lower = 0.0,
          double upper = 1.0,
          List<int> indices = const [],
          List<double> values = const [],
          Matcher matcher = throwsArgumentError,
        }) {
          expect(
            () => highs.addCol(
              cost: cost,
              lower: lower,
              upper: upper,
              indices: indices,
              values: values,
            ),
            matcher,
          );
        }

        void expectBadRow({
          double lower = 0.0,
          double upper = 1.0,
          List<int> indices = const [],
          List<double> values = const [],
          Matcher matcher = throwsArgumentError,
        }) {
          expect(
            () => highs.addRow(
              lower: lower,
              upper: upper,
              indices: indices,
              values: values,
            ),
            matcher,
          );
        }

        void expectBadCols({
          List<double> cost = const [1.0],
          List<double> lower = const [0.0],
          List<double> upper = const [1.0],
          Matrix? a,
          Matcher matcher = throwsArgumentError,
        }) {
          expect(
            () => highs.addCols(cost: cost, lower: lower, upper: upper, a: a),
            matcher,
          );
        }

        void expectBadRows({
          List<double> lower = const [0.0],
          List<double> upper = const [1.0],
          Matrix? a,
          Matcher matcher = throwsArgumentError,
        }) {
          expect(
            () => highs.addRows(lower: lower, upper: upper, a: a),
            matcher,
          );
        }

        // NaN bounds and costs.
        expect(
          () => highs.addVar(lower: double.nan, upper: 1.0),
          throwsArgumentError,
        );
        expect(
          () => highs.addVar(lower: 0.0, upper: double.nan),
          throwsArgumentError,
        );
        expect(
          () => highs.addVars(lower: [double.nan], upper: [1.0]),
          throwsArgumentError,
        );
        expect(
          () => highs.addVars(lower: [0.0], upper: [double.nan]),
          throwsArgumentError,
        );
        expectBadCol(cost: double.nan);
        expectBadCol(lower: double.nan);
        expectBadCol(upper: double.nan);
        expectBadCols(cost: [double.nan]);
        expectBadCols(lower: [double.nan]);
        expectBadCols(upper: [double.nan]);
        expectBadRow(lower: double.nan);
        expectBadRow(upper: double.nan);
        expectBadRows(lower: [double.nan]);
        expectBadRows(upper: [double.nan]);

        // Non-finite matrix values in addCol / addRow.
        for (final bad in [
          double.nan,
          double.infinity,
          double.negativeInfinity,
        ]) {
          expectBadCol(indices: [0], values: [bad]);
          expectBadRow(indices: [0], values: [bad]);
        }

        // Mismatched list lengths.
        expect(
          () => highs.addVars(lower: [0.0, 0.0], upper: [1.0]),
          throwsArgumentError,
        );
        expectBadCol(indices: [0], values: const []);
        expectBadCols(cost: [1.0, 2.0], lower: [0.0], upper: [1.0, 1.0]);
        expectBadCols(cost: [1.0, 2.0], lower: [0.0, 0.0], upper: [1.0]);
        expectBadRow(indices: [0, 1], values: [1.0]);
        expectBadRows(lower: [0.0], upper: [1.0, 2.0]);

        // Wrong Matrix format or dimensions for addCols / addRows.
        expectBadCols(
          a: Matrix.zeros(1, 1, format: HighsMatrixFormat.rowwise),
          matcher: throwsA(
            isA<ArgumentError>().having((e) => e.name, 'name', 'a.format'),
          ),
        );
        expectBadRows(
          a: Matrix.zeros(1, 2, format: HighsMatrixFormat.colwise),
          matcher: throwsA(
            isA<ArgumentError>().having((e) => e.name, 'name', 'a.format'),
          ),
        );
        expectBadCols(
          a: Matrix.zeros(2, 1, format: HighsMatrixFormat.colwise),
          matcher: throwsA(
            isA<ArgumentError>()
                .having((e) => e.name, 'name', 'a.rows')
                .having(
                  (e) => e.message.toString(),
                  'message',
                  contains('numRow'),
                ),
          ),
        );
        expectBadCols(
          a: Matrix.zeros(1, 2, format: HighsMatrixFormat.colwise),
          matcher: throwsA(
            isA<ArgumentError>()
                .having((e) => e.name, 'name', 'a.cols')
                .having(
                  (e) => e.message.toString(),
                  'message',
                  contains('cost.length'),
                ),
          ),
        );
        expectBadRows(
          a: Matrix.zeros(2, 2, format: HighsMatrixFormat.rowwise),
          matcher: throwsA(
            isA<ArgumentError>()
                .having((e) => e.name, 'name', 'a.rows')
                .having(
                  (e) => e.message.toString(),
                  'message',
                  contains('lower.length'),
                ),
          ),
        );
        expectBadRows(
          a: Matrix.zeros(1, 3, format: HighsMatrixFormat.rowwise),
          matcher: throwsA(
            isA<ArgumentError>()
                .having((e) => e.name, 'name', 'a.cols')
                .having(
                  (e) => e.message.toString(),
                  'message',
                  contains('numCol'),
                ),
          ),
        );

        // Out-of-range / negative / overflow indices throw RangeError.
        for (final badIdx in [-1, 1, 5, 0x80000000, -0x80000001]) {
          expectBadCol(
            indices: [badIdx],
            values: [1.0],
            matcher: throwsRangeError,
          );
        }
        for (final badIdx in [-1, 2, 5, 0x80000000, -0x80000001]) {
          expectBadRow(
            indices: [badIdx],
            values: [1.0],
            matcher: throwsRangeError,
          );
        }

        // Duplicate indices throw ArgumentError.
        expectBadCol(indices: [0, 0], values: [1.0, 2.0]);
        expectBadRow(indices: [0, 0], values: [1.0, 2.0]);

        // Invalid infinite bounds rejected by HiGHS with HighsException.
        expect(
          () => highs.addVar(lower: double.infinity, upper: double.infinity),
          throwsA(isA<HighsException>()),
        );
        expect(
          () => highs.addVar(lower: -double.infinity, upper: -double.infinity),
          throwsA(isA<HighsException>()),
        );
        expectBadCol(
          lower: double.infinity,
          upper: double.infinity,
          matcher: throwsA(isA<HighsException>()),
        );
        expectBadRow(
          lower: double.infinity,
          upper: double.infinity,
          matcher: throwsA(isA<HighsException>()),
        );
        expectBadRow(
          lower: -double.infinity,
          upper: -double.infinity,
          matcher: throwsA(isA<HighsException>()),
        );
      });
    });
  });
}
