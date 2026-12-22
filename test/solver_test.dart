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
import 'dart:io';

import 'package:highs/highs.dart';
import 'package:test/test.dart';

Solver _createSolver({bool silent = false}) {
  final solver = Solver();
  addTearDown(solver.dispose);
  if (silent) {
    solver.options.outputFlag = false;
  }
  return solver;
}

void _expectOptimal(
  Solver highs,
  double expectedObj,
  List<double> expectedColValue,
) {
  expect(highs.run(), equals(ModelStatus.optimal));
  expect(highs.objectiveValue, closeTo(expectedObj, 1e-6));
  final sol = highs.solution;
  expect(sol.colValue, hasLength(expectedColValue.length));
  for (var i = 0; i < expectedColValue.length; i++) {
    expect(sol.colValue[i], closeTo(expectedColValue[i], 1e-6));
  }
}

void main() {
  group('Solver', () {
    test('version returns expected HiGHS version', () {
      expect(Solver.version, equals('1.16.1'));
    });

    test('lifecycle and initial state', () {
      final highs = Solver();
      try {
        expect(highs.isDisposed, isFalse);
        expect(highs.pointer, isNot(equals(ffi.nullptr)));
        expect(highs.infinity, equals(double.infinity));
        expect(highs.infinity, greaterThan(0));
        expect(highs.runTime, greaterThanOrEqualTo(0));
        expect(highs.numCol, equals(0));
        expect(highs.numRow, equals(0));
        expect(highs.numNz, equals(0));
        expect(highs.hessianNumNz, equals(0));
        expect(highs.modelStatus, equals(ModelStatus.notSet));
        expect(highs.info.primalSolutionStatus, equals(SolutionStatus.none));
        expect(highs.info.dualSolutionStatus, equals(SolutionStatus.none));
        expect(highs.info.basisValidity, isFalse);
        expect(highs.info.centringStatus, equals(CentringStatus.none));

        highs.clear();
        highs.clearModel();
        highs.clearSolver();
      } finally {
        highs.dispose();
      }
      expect(highs.isDisposed, isTrue);
    });

    test('dispose is idempotent and prevents use after free', () {
      final highs = Solver();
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
      expect(() => highs.hessianNumNz, throwsStateError);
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
        () => highs.passModel(
          colCost: const [],
          colLower: const [],
          colUpper: const [],
          rowLower: const [],
          rowUpper: const [],
          a: emptyMatrix,
        ),
        throwsStateError,
      );
      expect(() => highs.passHessian(emptyMatrix), throwsStateError);
      expect(() => highs.clearHessian(), throwsStateError);
      expect(
        () => highs.addLinearObjective(
          LinearObjective(weight: 1.0, coefficients: const []),
        ),
        throwsStateError,
      );
      expect(() => highs.passLinearObjectives(const []), throwsStateError);
      expect(() => highs.clearLinearObjectives(), throwsStateError);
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
      expect(() => highs.objectiveSense, throwsStateError);
      expect(
        () => highs.objectiveSense = ObjectiveSense.maximize,
        throwsStateError,
      );
      expect(() => highs.objectiveOffset, throwsStateError);
      expect(() => highs.objectiveOffset = 1.0, throwsStateError);
      expect(() => highs.getColIntegrality(0), throwsStateError);
      expect(
        () => highs.changeColIntegrality(0, VariableType.integer),
        throwsStateError,
      );
      expect(
        () =>
            highs.changeColsIntegrality(cols: const [], integrality: const []),
        throwsStateError,
      );
      expect(() => highs.clearIntegrality(), throwsStateError);
      expect(() => highs.changeColCost(0, 1.0), throwsStateError);
      expect(
        () => highs.changeColsCost(cols: const [], cost: const []),
        throwsStateError,
      );
      expect(
        () => highs.changeColBounds(0, lower: 0.0, upper: 1.0),
        throwsStateError,
      );
      expect(
        () => highs.changeColsBounds(
          cols: const [],
          lower: const [],
          upper: const [],
        ),
        throwsStateError,
      );
      expect(
        () => highs.changeRowBounds(0, lower: 0.0, upper: 1.0),
        throwsStateError,
      );
      expect(
        () => highs.changeRowsBounds(
          rows: const [],
          lower: const [],
          upper: const [],
        ),
        throwsStateError,
      );
      expect(() => highs.changeCoeff(0, 0, 1.0), throwsStateError);
      expect(() => highs.deleteCols(const []), throwsStateError);
      expect(() => highs.deleteRows(const []), throwsStateError);
      expect(() => highs.run(), throwsStateError);
      expect(() => highs.getIis(), throwsStateError);
      expect(
        () => highs.feasibilityRelaxation(globalRhsPenalty: 1.0),
        throwsStateError,
      );
      expect(() => highs.modelStatus, throwsStateError);
      expect(() => highs.objectiveValue, throwsStateError);
      expect(() => highs.solution, throwsStateError);
      expect(() => highs.basis, throwsStateError);
      expect(
        () => highs.basis = Basis(colStatus: const [], rowStatus: const []),
        throwsStateError,
      );
      expect(() => highs.setLogicalBasis(), throwsStateError);
      expect(
        () => highs.solution = Solution(colValue: const []),
        throwsStateError,
      );
      expect(
        () => highs.setSparseSolution(cols: const [], values: const []),
        throwsStateError,
      );
      expect(() => highs.readModel('model.lp'), throwsStateError);
      expect(() => highs.writeModel('model.lp'), throwsStateError);
      expect(() => highs.writeSolution('sol.txt'), throwsStateError);
      expect(() => highs.writeSolutionPretty('sol.txt'), throwsStateError);
      expect(() => highs.setModelName('m'), throwsStateError);
      expect(() => highs.setColName(0, 'x0'), throwsStateError);
      expect(() => highs.getColName(0), throwsStateError);
      expect(() => highs.getColByName('x0'), throwsStateError);
      expect(() => highs.setRowName(0, 'r0'), throwsStateError);
      expect(() => highs.getRowName(0), throwsStateError);
      expect(() => highs.getRowByName('r0'), throwsStateError);
      expect(() => highs.info.basisValidity, throwsStateError);
      expect(() => highs.info.simplexIterationCount, throwsStateError);
      expect(() => highs.info.mipGap, throwsStateError);
      expect(() => highs.info.mipNodeCount, throwsStateError);
    });

    group('options', () {
      test('round-trips bool, int, double, and string options', () {
        final highs = _createSolver();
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
        final highs = _createSolver(silent: true);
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
          final highs = _createSolver();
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
        final highs = _createSolver(silent: true);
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
        final highs = _createSolver(silent: true);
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
          final highs = _createSolver(silent: true);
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
        final highs = _createSolver(silent: true);

        // minimize x0 + 2*x1
        // s.t.     x0 + x1 >= 3
        //        2*x0 + x1 >= 4
        //          x0 >= 0, x1 >= 0
        final a = Matrix.fromDense([
          [1.0, 1.0],
          [2.0, 1.0],
        ], format: MatrixFormat.colwise);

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
        expect(status, equals(ModelStatus.optimal));
        expect(highs.modelStatus, equals(ModelStatus.optimal));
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
        expect(info.primalSolutionStatus, equals(SolutionStatus.feasible));
        expect(info.dualSolutionStatus, equals(SolutionStatus.feasible));
        expect(info.objectiveFunctionValue, closeTo(3.0, 1e-6));
      });

      test('solves LP maximization with offset and CSR matrix', () {
        final highs = _createSolver(silent: true);

        // maximize 3*x0 + 2*x1 + 10
        // s.t.     x0 + x1 <= 4
        //        2*x0 + x1 <= 6
        //          x0 >= 0, x1 >= 0
        final a = Matrix.fromDense([
          [1.0, 1.0],
          [2.0, 1.0],
        ], format: MatrixFormat.rowwise);

        highs.passLp(
          colCost: [3.0, 2.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [-double.infinity, -double.infinity],
          rowUpper: [4.0, 6.0],
          a: a,
          sense: ObjectiveSense.maximize,
          offset: 10.0,
        );

        final status = highs.run();
        expect(status, equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(20.0, 1e-6));

        final sol = highs.solution;
        expect(sol.colValue[0], closeTo(2.0, 1e-6));
        expect(sol.colValue[1], closeTo(2.0, 1e-6));
        expect(sol.rowValue[0], closeTo(4.0, 1e-6));
        expect(sol.rowValue[1], closeTo(6.0, 1e-6));
      });

      test('detects infeasible LP', () {
        final highs = _createSolver(silent: true);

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
        expect(status, equals(ModelStatus.infeasible));
        expect(highs.modelStatus, equals(ModelStatus.infeasible));
      });

      test('detects unbounded LP', () {
        final highs = _createSolver(silent: true);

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
            equals(ModelStatus.unbounded),
            equals(ModelStatus.unboundedOrInfeasible),
          ),
        );
      });

      test('solves pure integer MIP with null duals and queries MIP info', () {
        final highs = _createSolver(silent: true);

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
          integrality: [VariableType.integer, VariableType.integer],
          sense: ObjectiveSense.maximize,
        );

        final status = highs.run();
        expect(status, equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(23.0, 1e-6));

        final sol = highs.solution;
        expect(sol.colValue[0], closeTo(3.0, 1e-6));
        expect(sol.colValue[1], closeTo(2.0, 1e-6));
        expect(sol.colDual, isNull);
        expect(sol.rowDual, isNull);

        final info = highs.info;
        expect(info.primalSolutionStatus, equals(SolutionStatus.feasible));
        expect(info.dualSolutionStatus, equals(SolutionStatus.none));
        expect(info.mipNodeCount, greaterThanOrEqualTo(0));
        expect(info.mipGap, closeTo(0.0, 1e-6));
        expect(info.mipDualBound, closeTo(23.0, 1e-6));
      });

      test('solves mixed continuous and integer MIP', () {
        final highs = _createSolver(silent: true);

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
          integrality: [VariableType.integer, VariableType.continuous],
        );

        final status = highs.run();
        expect(status, equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(2.5, 1e-6));

        final sol = highs.solution;
        expect(sol.colValue[0], closeTo(2.0, 1e-6));
        expect(sol.colValue[1], closeTo(0.5, 1e-6));
        expect(sol.colDual, isNull);
        expect(sol.rowDual, isNull);
      });

      test('handles empty 0x0 LP and implicitInteger MIP variable', () {
        final highs = _createSolver(silent: true);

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
        expect(highs.run(), equals(ModelStatus.modelEmpty));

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
          integrality: [VariableType.implicitInteger],
        );
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(2.0, 1e-6));
        expect(highs.solution.colValue, equals([2.0]));
      });

      test('validates dimensions, NaN vectors, and non-finite offset', () {
        final highs = _createSolver(silent: true);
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
            integrality: [VariableType.integer, VariableType.continuous],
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
      test(
        'addVar and addVars add zero-cost variables and handle empty lists',
        () {
          final highs = _createSolver(silent: true);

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

          expect(highs.run(), equals(ModelStatus.optimal));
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
          final highs = _createSolver(silent: true);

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

          _expectOptimal(highs, 3.0, [3.0, 0.0]);
        },
      );

      test(
        'builds LP column-wise with addRow (empty) then addCol (populated)',
        () {
          final highs = _createSolver(silent: true);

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

          _expectOptimal(highs, 7.0, [2.0, 1.0]);
        },
      );

      test(
        'addCols supports null, zero-nnz, populated CSC, and empty lists',
        () {
          final highs = _createSolver(silent: true);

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
            ], format: MatrixFormat.colwise),
          );
          expect(highs.numCol, equals(2));
          expect(highs.numNz, equals(4));

          // Add a zero-nnz colwise matrix batch and a null-matrix batch.
          highs.addCols(
            cost: [10.0],
            lower: [1.0],
            upper: [2.0],
            a: Matrix.zeros(2, 1, format: MatrixFormat.colwise),
          );
          highs.addCols(cost: [5.0], lower: [0.0], upper: [1.0]);
          expect(highs.numCol, equals(4));
          expect(highs.numNz, equals(4));

          // Empty batch with matching 2x0 matrix.
          highs.addCols(
            cost: const [],
            lower: const [],
            upper: const [],
            a: Matrix.zeros(2, 0, format: MatrixFormat.colwise),
          );
          expect(highs.numCol, equals(4));

          // x0=2, x1=1 (cost 7), x2=1 (cost 10), x3=0 (cost 0) -> obj = 17.
          _expectOptimal(highs, 17.0, [2.0, 1.0, 1.0, 0.0]);
        },
      );

      test(
        'addRows supports null, zero-nnz, populated CSR, and empty lists',
        () {
          final highs = _createSolver(silent: true);

          // Empty batch and zero-col matrix on 0-col model.
          highs.addRows(lower: const [], upper: const []);
          expect(highs.numRow, equals(0));

          highs.addRows(
            lower: [-double.infinity],
            upper: [double.infinity],
            a: Matrix.zeros(1, 0, format: MatrixFormat.rowwise),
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
            ], format: MatrixFormat.rowwise),
          );
          // Zero-nnz rowwise batch (0 <= 0 <= 1) and null-matrix batch.
          highs.addRows(
            lower: [0.0],
            upper: [1.0],
            a: Matrix.zeros(1, 2, format: MatrixFormat.rowwise),
          );
          highs.addRows(lower: [-double.infinity], upper: [double.infinity]);
          // Empty batch with matching 0x2 matrix.
          highs.addRows(
            lower: const [],
            upper: const [],
            a: Matrix.zeros(0, 2, format: MatrixFormat.rowwise),
          );

          expect(highs.numRow, equals(4));
          expect(highs.numNz, equals(4));

          _expectOptimal(highs, 3.0, [3.0, 0.0]);
        },
      );

      test('handles kHighsStatusWarning for tiny matrix coefficient', () {
        final highs = _createSolver(silent: true);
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
        final empty = _createSolver(silent: true);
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

        final highs = _createSolver(silent: true);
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
          a: Matrix.zeros(1, 1, format: MatrixFormat.rowwise),
          matcher: throwsA(
            isA<ArgumentError>().having((e) => e.name, 'name', 'a.format'),
          ),
        );
        expectBadRows(
          a: Matrix.zeros(1, 2, format: MatrixFormat.colwise),
          matcher: throwsA(
            isA<ArgumentError>().having((e) => e.name, 'name', 'a.format'),
          ),
        );
        expectBadCols(
          a: Matrix.zeros(2, 1, format: MatrixFormat.colwise),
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
          a: Matrix.zeros(1, 2, format: MatrixFormat.colwise),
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
          a: Matrix.zeros(2, 2, format: MatrixFormat.rowwise),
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
          a: Matrix.zeros(1, 3, format: MatrixFormat.rowwise),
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

      test('addVar supports optional integrality for all VariableTypes and '
          'MIP solving', () {
        final highs = _createSolver(silent: true);

        final c0 = highs.addVar(lower: 0.0, upper: 5.0);
        final c1 = highs.addVar(
          lower: 0.0,
          upper: 5.0,
          integrality: VariableType.integer,
        );
        final c2 = highs.addVar(
          lower: 2.0,
          upper: 5.0,
          integrality: VariableType.semiContinuous,
        );
        final c3 = highs.addVar(
          lower: 2.0,
          upper: 5.0,
          integrality: VariableType.semiInteger,
        );
        final c4 = highs.addVar(
          lower: 0.0,
          upper: 5.0,
          integrality: VariableType.implicitInteger,
        );

        expect([c0, c1, c2, c3, c4], equals([0, 1, 2, 3, 4]));
        expect(highs.getColIntegrality(c0), equals(VariableType.continuous));
        expect(highs.getColIntegrality(c1), equals(VariableType.integer));
        expect(
          highs.getColIntegrality(c2),
          equals(VariableType.semiContinuous),
        );
        expect(highs.getColIntegrality(c3), equals(VariableType.semiInteger));
        expect(
          highs.getColIntegrality(c4),
          equals(VariableType.implicitInteger),
        );

        // Solve a MIP built via addVar + changeColCost:
        // minimize x0 + x1 s.t. x0 + x1 >= 2.5, x0 continuous in [0, 1],
        // x1 integer in [0, 5]. Optimal: x0 = 0.5, x1 = 2, obj = 2.5.
        final mip = _createSolver(silent: true);
        final x0 = mip.addVar(lower: 0.0, upper: 1.0);
        final x1 = mip.addVar(
          lower: 0.0,
          upper: 5.0,
          integrality: VariableType.integer,
        );
        mip.changeColsCost(cols: [x0, x1], cost: [1.0, 1.0]);
        mip.addRow(lower: 2.5, indices: [x0, x1], values: [1.0, 1.0]);

        expect(mip.getColIntegrality(x0), equals(VariableType.continuous));
        expect(mip.getColIntegrality(x1), equals(VariableType.integer));
        expect(mip.run(), equals(ModelStatus.optimal));
        expect(mip.objectiveValue, closeTo(2.5, 1e-6));
        final sol = mip.solution;
        expect(sol.colValue[x0], closeTo(0.5, 1e-6));
        expect(sol.colValue[x1], closeTo(2.0, 1e-6));
        expect(sol.colDual, isNull);
      });

      test('addCol supports optional integrality with empty and populated '
          'sparse entries', () {
        // Row-first (populated indices/values) and empty sparse entries.
        final highs = _createSolver(silent: true);
        // minimize 10*x0 + 3*x1 + 2*x2
        // s.t.     x0 + x1 >= 2.5  (row 0)
        //          x0 in [0, 5] continuous
        //          x1 in [0, 5] integer
        //          x2 in [1, 4] semiInteger (empty sparse entries -> 0)
        // Optimal: x0 = 0, x1 = 3, x2 = 0 -> obj = 9.0.
        final r0 = highs.addRow(lower: 2.5);
        final x0 = highs.addCol(
          cost: 10.0,
          lower: 0.0,
          upper: 5.0,
          indices: [r0],
          values: [1.0],
        );
        final x1 = highs.addCol(
          cost: 3.0,
          lower: 0.0,
          upper: 5.0,
          indices: [r0],
          values: [1.0],
          integrality: VariableType.integer,
        );
        final x2 = highs.addCol(
          cost: 2.0,
          lower: 1.0,
          upper: 4.0,
          integrality: VariableType.semiInteger,
        );

        expect([x0, x1, x2], equals([0, 1, 2]));
        expect(highs.getColIntegrality(x0), equals(VariableType.continuous));
        expect(highs.getColIntegrality(x1), equals(VariableType.integer));
        expect(highs.getColIntegrality(x2), equals(VariableType.semiInteger));

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(9.0, 1e-6));
        final sol = highs.solution;
        expect(sol.colValue[x0], closeTo(0.0, 1e-6));
        expect(sol.colValue[x1], closeTo(3.0, 1e-6));
        expect(sol.colValue[x2], closeTo(0.0, 1e-6));
        expect(sol.colDual, isNull);
      });

      test('addVars supports optional integrality, empty and all-continuous '
          'batches, and appending to existing LP and MIP models', () {
        final highs = _createSolver(silent: true);

        // Empty batch with explicit empty integrality.
        highs.addVars(lower: const [], upper: const [], integrality: const []);
        expect(highs.numCol, equals(0));

        // Initial LP batch with integrality: null (cols 0, 1).
        highs.addVars(lower: [0.0, 0.0], upper: [5.0, 5.0]);
        // All-continuous batch appended onto LP (cols 2, 3).
        highs.addVars(
          lower: [0.0, 0.0],
          upper: [5.0, 5.0],
          integrality: [VariableType.continuous, VariableType.continuous],
        );
        // Verify model stays LP (duals available) when no non-continuous vars.
        highs.changeColsCost(cols: [0, 1, 2, 3], cost: [1.0, 1.0, 1.0, 1.0]);
        highs.addRow(lower: 1.5, indices: [0], values: [1.0]);
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.solution.colDual, isNotNull);

        // Append mixed-type batch onto existing LP (startCol = 4: cols 4..6).
        highs.addVars(
          lower: [0.0, 2.0, 0.0],
          upper: [5.0, 5.0, 5.0],
          integrality: [
            VariableType.integer,
            VariableType.semiContinuous,
            VariableType.implicitInteger,
          ],
        );
        // Append another mixed batch onto existing MIP (startCol = 7: cols 7, 8).
        highs.addVars(
          lower: [0.0, 2.0],
          upper: [5.0, 5.0],
          integrality: [VariableType.continuous, VariableType.semiInteger],
        );
        // Append null integrality onto existing MIP (startCol = 9: col 9).
        highs.addVars(lower: [0.0], upper: [5.0]);

        expect(highs.numCol, equals(10));
        expect(
          [for (var i = 0; i < highs.numCol; i++) highs.getColIntegrality(i)],
          equals([
            VariableType.continuous,
            VariableType.continuous,
            VariableType.continuous,
            VariableType.continuous,
            VariableType.integer,
            VariableType.semiContinuous,
            VariableType.implicitInteger,
            VariableType.continuous,
            VariableType.semiInteger,
            VariableType.continuous,
          ]),
        );

        // Add constraint requiring col 4 (integer) >= 1.5 with cost 2.0.
        highs.changeColCost(4, 2.0);
        highs.addRow(lower: 1.5, indices: [4], values: [1.0]);
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.solution.colValue[0], closeTo(1.5, 1e-6));
        expect(highs.solution.colValue[4], closeTo(2.0, 1e-6));
        expect(highs.solution.colDual, isNull);
      });

      test('addCols supports optional integrality with null and CSC matrices '
          'and appending to existing LP and MIP models', () {
        final highs = _createSolver(silent: true);

        // Empty batch with explicit empty integrality.
        highs.addCols(
          cost: const [],
          lower: const [],
          upper: const [],
          integrality: const [],
        );
        expect(highs.numCol, equals(0));

        // Create 2 rows first:
        // row 0: >= 2.5
        // row 1: >= 1.5
        highs.addRows(
          lower: [2.5, 1.5],
          upper: [double.infinity, double.infinity],
        );

        // Initial LP batch with integrality: null and populated CSC (col 0).
        highs.addCols(
          cost: [10.0],
          lower: [0.0],
          upper: [5.0],
          a: Matrix.fromDense([
            [1.0],
            [1.0],
          ], format: MatrixFormat.colwise),
        );
        // All-continuous batch with a: null (col 1).
        highs.addCols(
          cost: [1.0],
          lower: [0.0],
          upper: [5.0],
          integrality: [VariableType.continuous],
        );
        // Solve as LP: x0 = 2.5, x1 = 0 -> obj = 25.0, duals present.
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(25.0, 1e-6));
        expect(highs.solution.colDual, isNotNull);

        // Append mixed batch with populated CSC onto existing LP (cols 2, 3),
        // transitioning the model from LP to MIP:
        // col 2 (integer, cost 3.0) covers row 0 with coeff 1.0
        // col 3 (continuous, cost 4.0) covers row 1 with coeff 1.0
        highs.addCols(
          cost: [3.0, 4.0],
          lower: [0.0, 0.0],
          upper: [5.0, 5.0],
          a: Matrix.fromDense([
            [1.0, 0.0],
            [0.0, 1.0],
          ], format: MatrixFormat.colwise),
          integrality: [VariableType.integer, VariableType.continuous],
        );

        // Append another mixed batch with a: null onto existing MIP (cols 4, 5).
        highs.addCols(
          cost: [1.0, 2.0],
          lower: [2.0, 2.0],
          upper: [5.0, 5.0],
          integrality: [VariableType.semiContinuous, VariableType.semiInteger],
        );

        expect(highs.numCol, equals(6));
        expect(
          [for (var i = 0; i < highs.numCol; i++) highs.getColIntegrality(i)],
          equals([
            VariableType.continuous,
            VariableType.continuous,
            VariableType.integer,
            VariableType.continuous,
            VariableType.semiContinuous,
            VariableType.semiInteger,
          ]),
        );

        // Optimal MIP: x0 = 0, x1 = 0, x2 = 3 (cost 9), x3 = 1.5 (cost 6),
        // x4 = 0, x5 = 0 -> obj = 15.0.
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(15.0, 1e-6));
        final sol = highs.solution;
        expect(sol.colValue[0], closeTo(0.0, 1e-6));
        expect(sol.colValue[1], closeTo(0.0, 1e-6));
        expect(sol.colValue[2], closeTo(3.0, 1e-6));
        expect(sol.colValue[3], closeTo(1.5, 1e-6));
        expect(sol.colValue[4], closeTo(0.0, 1e-6));
        expect(sol.colValue[5], closeTo(0.0, 1e-6));
        expect(sol.colDual, isNull);
      });

      test('addVars and addCols validate integrality length without mutating '
          'native state', () {
        final highs = _createSolver(silent: true);
        highs.addVar(lower: 0.0, upper: 1.0, integrality: VariableType.integer);
        expect(highs.numCol, equals(1));

        final integralityArgError = isA<ArgumentError>().having(
          (e) => e.name,
          'name',
          'integrality',
        );

        // addVars: shorter, longer, and non-empty on empty bounds.
        expect(
          () => highs.addVars(
            lower: [0.0, 0.0],
            upper: [1.0, 1.0],
            integrality: [VariableType.integer],
          ),
          throwsA(integralityArgError),
        );
        expect(
          () => highs.addVars(
            lower: [0.0],
            upper: [1.0],
            integrality: [VariableType.integer, VariableType.continuous],
          ),
          throwsA(integralityArgError),
        );
        expect(
          () => highs.addVars(
            lower: const [],
            upper: const [],
            integrality: [VariableType.integer],
          ),
          throwsA(integralityArgError),
        );

        // addCols: shorter, longer, and non-empty on empty costs.
        expect(
          () => highs.addCols(
            cost: [1.0, 2.0],
            lower: [0.0, 0.0],
            upper: [1.0, 1.0],
            integrality: [VariableType.integer],
          ),
          throwsA(integralityArgError),
        );
        expect(
          () => highs.addCols(
            cost: [1.0],
            lower: [0.0],
            upper: [1.0],
            integrality: [VariableType.integer, VariableType.continuous],
          ),
          throwsA(integralityArgError),
        );
        expect(
          () => highs.addCols(
            cost: const [],
            lower: const [],
            upper: const [],
            integrality: [VariableType.integer],
          ),
          throwsA(integralityArgError),
        );

        // Model state must be completely untouched.
        expect(highs.numCol, equals(1));
        expect(highs.getColIntegrality(0), equals(VariableType.integer));
      });
    });

    group('in-place model modification', () {
      test(
        'objectiveSense and objectiveOffset defaults, set, and re-solve',
        () {
          final highs = _createSolver(silent: true);

          // Defaults on an empty model.
          expect(highs.objectiveSense, equals(ObjectiveSense.minimize));
          expect(highs.objectiveOffset, equals(0.0));

          // Load LP: min/max 2*x0 + offset, 1 <= x0 <= 4.
          highs.passLp(
            colCost: [2.0],
            colLower: [1.0],
            colUpper: [4.0],
            rowLower: const [],
            rowUpper: const [],
            a: Matrix.zeros(0, 1),
            sense: ObjectiveSense.maximize,
            offset: 3.5,
          );
          expect(highs.objectiveSense, equals(ObjectiveSense.maximize));
          expect(highs.objectiveOffset, equals(3.5));
          _expectOptimal(highs, 11.5, [4.0]);

          // Switch to minimize and change offset.
          highs.objectiveSense = ObjectiveSense.minimize;
          highs.objectiveOffset = -1.5;
          expect(highs.objectiveSense, equals(ObjectiveSense.minimize));
          expect(highs.objectiveOffset, equals(-1.5));
          _expectOptimal(highs, 0.5, [1.0]);

          // Non-finite offsets throw ArgumentError.
          for (final bad in [
            double.nan,
            double.infinity,
            double.negativeInfinity,
          ]) {
            expect(() => highs.objectiveOffset = bad, throwsArgumentError);
          }
        },
      );

      test('integrality query, single/batch updates, and clearIntegrality', () {
        final highs = _createSolver(silent: true);

        // clearIntegrality on an empty model is a clean no-op.
        highs.clearIntegrality();

        // max 5*x0 + 4*x1 s.t. x0 + x1 <= 5, 10*x0 + 6*x1 <= 45, x >= 0.
        // LP relaxation optimum: x0 = 3.75, x1 = 1.25, obj = 23.75.
        // Pure integer optimum:  x0 = 3,    x1 = 2,    obj = 23.
        highs.passLp(
          colCost: [5.0, 4.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [-double.infinity, -double.infinity],
          rowUpper: [5.0, 45.0],
          a: Matrix.fromDense([
            [1.0, 1.0],
            [10.0, 6.0],
          ]),
          sense: ObjectiveSense.maximize,
        );
        expect(highs.getColIntegrality(0), equals(VariableType.continuous));
        expect(highs.getColIntegrality(1), equals(VariableType.continuous));

        // clearIntegrality on a continuous LP preserves model data and options.
        highs.clearIntegrality();
        expect(highs.options.outputFlag, isFalse);
        _expectOptimal(highs, 23.75, [3.75, 1.25]);

        // Single-column integrality change.
        highs.changeColIntegrality(0, VariableType.integer);
        expect(highs.getColIntegrality(0), equals(VariableType.integer));
        expect(highs.getColIntegrality(1), equals(VariableType.continuous));

        // Batch integrality change with unsorted indices and distinct values
        // verifies paired permutation; empty list is a no-op.
        highs.changeColsIntegrality(cols: const [], integrality: const []);
        highs.changeColsIntegrality(
          cols: [1, 0],
          integrality: [VariableType.integer, VariableType.continuous],
        );
        expect(highs.getColIntegrality(0), equals(VariableType.continuous));
        expect(highs.getColIntegrality(1), equals(VariableType.integer));

        highs.changeColsIntegrality(
          cols: [1, 0],
          integrality: [VariableType.integer, VariableType.integer],
        );
        expect(highs.getColIntegrality(0), equals(VariableType.integer));
        expect(highs.getColIntegrality(1), equals(VariableType.integer));

        // Solve as MIP.
        _expectOptimal(highs, 23.0, [3.0, 2.0]);
        expect(highs.solution.colDual, isNull);

        // Relax back to LP via clearIntegrality: clears status/solution while
        // preserving options, then re-solves as continuous LP.
        highs.clearIntegrality();
        expect(highs.modelStatus, equals(ModelStatus.notSet));
        expect(() => highs.solution, throwsA(isA<HighsException>()));
        expect(highs.options.outputFlag, isFalse);
        expect(highs.getColIntegrality(0), equals(VariableType.continuous));
        expect(highs.getColIntegrality(1), equals(VariableType.continuous));
        _expectOptimal(highs, 23.75, [3.75, 1.25]);
        expect(highs.solution.colDual, isNotNull);
      });

      test('changeColCost and changeColsCost update optimal solution', () {
        final highs = _createSolver(silent: true);

        // min c0*x0 + c1*x1 + c2*x2 s.t. x0 + x1 + x2 == 4, 0 <= x <= 4.
        highs.passLp(
          colCost: [1.0, 5.0, 10.0],
          colLower: [0.0, 0.0, 0.0],
          colUpper: [4.0, 4.0, 4.0],
          rowLower: [4.0],
          rowUpper: [4.0],
          a: Matrix.fromDense([
            [1.0, 1.0, 1.0],
          ]),
        );
        _expectOptimal(highs, 4.0, [4.0, 0.0, 0.0]);

        // Make x1 cheapest via changeColCost.
        highs.changeColCost(1, 0.5);
        _expectOptimal(highs, 2.0, [0.0, 4.0, 0.0]);

        // Empty list is a no-op; unsorted batch makes x2 cheapest.
        highs.changeColsCost(cols: const [], cost: const []);
        highs.changeColsCost(cols: [2, 1], cost: [0.25, 3.0]);
        _expectOptimal(highs, 1.0, [0.0, 0.0, 4.0]);
      });

      test('changeColBounds, changeColsBounds, changeRowBounds, and '
          'changeRowsBounds update optimal solution', () {
        final highs = _createSolver(silent: true);

        // min x0 + 2*x1 s.t. x0 + x1 >= 3, 2*x0 + x1 >= 4, 0 <= x <= inf.
        highs.passLp(
          colCost: [1.0, 2.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [3.0, 4.0],
          rowUpper: [double.infinity, double.infinity],
          a: Matrix.fromDense([
            [1.0, 1.0],
            [2.0, 1.0],
          ]),
        );
        _expectOptimal(highs, 3.0, [3.0, 0.0]);

        // Cap x0 <= 2 via changeColBounds -> x0 = 2, x1 = 1, obj = 4.
        highs.changeColBounds(0, lower: 0.0, upper: 2.0);
        _expectOptimal(highs, 4.0, [2.0, 1.0]);

        // Unsorted changeColsBounds + empty no-op: x0 in [1, 1], x1 in [2, 5].
        highs.changeColsBounds(
          cols: const [],
          lower: const [],
          upper: const [],
        );
        highs.changeColsBounds(
          cols: [1, 0],
          lower: [2.0, 1.0],
          upper: [5.0, 1.0],
        );
        _expectOptimal(highs, 5.0, [1.0, 2.0]);

        // Restore col bounds to [0, inf] and tighten row 0 via changeRowBounds:
        // x0 + x1 >= 6 -> x0 = 6, x1 = 0, obj = 6.
        highs.changeColsBounds(
          cols: [0, 1],
          lower: [0.0, 0.0],
          upper: [double.infinity, double.infinity],
        );
        highs.changeRowBounds(0, lower: 6.0, upper: double.infinity);
        _expectOptimal(highs, 6.0, [6.0, 0.0]);

        // Unsorted changeRowsBounds + empty no-op:
        // row 1: 2*x0 + x1 <= 4, row 0: x0 + x1 >= 3 -> x0 = 1, x1 = 2, obj = 5.
        highs.changeRowsBounds(
          rows: const [],
          lower: const [],
          upper: const [],
        );
        highs.changeRowsBounds(
          rows: [1, 0],
          lower: [-double.infinity, 3.0],
          upper: [4.0, double.infinity],
        );
        _expectOptimal(highs, 5.0, [1.0, 2.0]);

        // Invalid infinite bounds rejected by HiGHS with HighsException.
        expect(
          () => highs.changeColBounds(
            0,
            lower: double.infinity,
            upper: double.infinity,
          ),
          throwsA(isA<HighsException>()),
        );
        expect(
          () => highs.changeRowBounds(
            0,
            lower: -double.infinity,
            upper: -double.infinity,
          ),
          throwsA(isA<HighsException>()),
        );
      });

      test(
        'changeCoeff modifies, adds, zeroes, and warns on tiny/absent zeros',
        () {
          final highs = _createSolver(silent: true);

          // min x0 + x1 s.t. x0 >= 4, x0, x1 >= 0.
          highs.passLp(
            colCost: [1.0, 1.0],
            colLower: [0.0, 0.0],
            colUpper: [double.infinity, double.infinity],
            rowLower: [4.0],
            rowUpper: [double.infinity],
            a: Matrix.fromDense([
              [1.0, 0.0],
            ]),
          );
          expect(highs.numNz, equals(1));
          _expectOptimal(highs, 4.0, [4.0, 0.0]);

          // Modify existing nonzero: 2*x0 >= 4 -> x0 = 2, obj = 2.
          highs.changeCoeff(0, 0, 2.0);
          expect(highs.numNz, equals(1));
          _expectOptimal(highs, 2.0, [2.0, 0.0]);

          // Add new nonzero: 2*x0 + 4*x1 >= 4 -> x1 = 1, obj = 1.
          highs.changeCoeff(0, 1, 4.0);
          expect(highs.numNz, equals(2));
          _expectOptimal(highs, 1.0, [0.0, 1.0]);

          // Zero existing nonzero (0, 1) -> back to 2*x0 >= 4 -> x0 = 2.
          highs.changeCoeff(0, 1, 0.0);
          expect(highs.numNz, equals(1));
          _expectOptimal(highs, 2.0, [2.0, 0.0]);

          // Zeroing an already-absent entry and passing a tiny value (1e-12)
          // return kHighsStatusWarning (must not throw); passing 1e-12 on an
          // existing entry removes it cleanly.
          highs.changeCoeff(0, 1, 0.0);
          highs.changeCoeff(0, 1, 1e-12);
          expect(highs.numNz, equals(1));
          highs.changeCoeff(0, 0, 1e-12);
          expect(highs.numNz, equals(0));

          // Matrix values >= large_matrix_value (default 1e15) fail in HiGHS.
          expect(
            () => highs.changeCoeff(0, 0, 1e15),
            throwsA(isA<HighsException>()),
          );

          // Non-finite values throw ArgumentError.
          for (final bad in [
            double.nan,
            double.infinity,
            double.negativeInfinity,
          ]) {
            expect(() => highs.changeCoeff(0, 0, bad), throwsArgumentError);
          }
        },
      );

      test(
        'deleteCols and deleteRows handle single, unsorted, and empty sets',
        () {
          final highs = _createSolver(silent: true);

          // min 1*x0 + 2*x1 + 3*x2 + 4*x3
          // r0: x0 + x1 >= 2
          // r1: x1 + x2 >= 3
          // r2: x2 + x3 >= 4
          // r3: x0 + x3 >= 5
          highs.passLp(
            colCost: [1.0, 2.0, 3.0, 4.0],
            colLower: [0.0, 0.0, 0.0, 0.0],
            colUpper: [
              double.infinity,
              double.infinity,
              double.infinity,
              double.infinity,
            ],
            rowLower: [2.0, 3.0, 4.0, 5.0],
            rowUpper: [
              double.infinity,
              double.infinity,
              double.infinity,
              double.infinity,
            ],
            a: Matrix.fromDense([
              [1.0, 1.0, 0.0, 0.0],
              [0.0, 1.0, 1.0, 0.0],
              [0.0, 0.0, 1.0, 1.0],
              [1.0, 0.0, 0.0, 1.0],
            ]),
          );
          expect(highs.numCol, equals(4));
          expect(highs.numRow, equals(4));
          expect(highs.numNz, equals(8));

          // Empty deletes are clean no-ops.
          highs.deleteCols(const []);
          highs.deleteRows(const []);
          expect(highs.numCol, equals(4));
          expect(highs.numRow, equals(4));

          // Delete single row r3 (x0 + x3 >= 5).
          highs.deleteRows([3]);
          expect(highs.numRow, equals(3));
          expect(highs.numNz, equals(6));

          // Delete unsorted rows [2, 0] -> only r1 (x1 + x2 >= 3) remains;
          // caller list must not be mutated.
          final rowsToDelete = [2, 0];
          highs.deleteRows(rowsToDelete);
          expect(rowsToDelete, equals([2, 0]));
          expect(highs.numRow, equals(1));
          expect(highs.numNz, equals(2));

          // Delete unsorted cols [3, 0] -> x1 (cost 2) and x2 (cost 3) remain;
          // caller list must not be mutated.
          final colsToDelete = [3, 0];
          highs.deleteCols(colsToDelete);
          expect(colsToDelete, equals([3, 0]));
          expect(highs.numCol, equals(2));
          expect(highs.numNz, equals(2));
          // min 2*y0 + 3*y1 s.t. y0 + y1 >= 3 -> y0 = 3, y1 = 0, obj = 6.
          _expectOptimal(highs, 6.0, [3.0, 0.0]);

          // Delete single col 0 -> only y1 (cost 3, y1 >= 3) remains.
          highs.deleteCols([0]);
          expect(highs.numCol, equals(1));
          expect(highs.numNz, equals(1));
          _expectOptimal(highs, 9.0, [3.0]);
        },
      );

      test('validates index bounds, duplicates, lengths, and NaN values', () {
        void expectBadCol(Solver s, int badCol) {
          expect(() => s.getColIntegrality(badCol), throwsRangeError);
          expect(
            () => s.changeColIntegrality(badCol, VariableType.integer),
            throwsRangeError,
          );
          expect(
            () => s.changeColsIntegrality(
              cols: [badCol],
              integrality: [VariableType.integer],
            ),
            throwsRangeError,
          );
          expect(() => s.changeColCost(badCol, 1.0), throwsRangeError);
          expect(
            () => s.changeColsCost(cols: [badCol], cost: [1.0]),
            throwsRangeError,
          );
          expect(
            () => s.changeColBounds(badCol, lower: 0.0, upper: 1.0),
            throwsRangeError,
          );
          expect(
            () =>
                s.changeColsBounds(cols: [badCol], lower: [0.0], upper: [1.0]),
            throwsRangeError,
          );
          expect(() => s.deleteCols([badCol]), throwsRangeError);
        }

        void expectBadRow(Solver s, int badRow) {
          expect(
            () => s.changeRowBounds(badRow, lower: 0.0, upper: 1.0),
            throwsRangeError,
          );
          expect(
            () =>
                s.changeRowsBounds(rows: [badRow], lower: [0.0], upper: [1.0]),
            throwsRangeError,
          );
          expect(() => s.deleteRows([badRow]), throwsRangeError);
        }

        // Out-of-range on an empty 0x0 model.
        final empty = _createSolver(silent: true);
        expectBadCol(empty, 0);
        expectBadRow(empty, 0);
        expect(() => empty.changeCoeff(0, 0, 1.0), throwsRangeError);

        // Populated model with 2 cols, 1 row.
        final highs = _createSolver(silent: true);
        highs.addCols(cost: [1.0, 1.0], lower: [0.0, 0.0], upper: [10.0, 10.0]);
        highs.addRows(lower: [0.0], upper: [10.0]);

        for (final badCol in [-1, 2]) {
          expectBadCol(highs, badCol);
          expect(() => highs.changeCoeff(0, badCol, 1.0), throwsRangeError);
        }
        for (final badRow in [-1, 1]) {
          expectBadRow(highs, badRow);
          expect(() => highs.changeCoeff(badRow, 0, 1.0), throwsRangeError);
        }

        // Duplicate indices.
        expect(
          () => highs.changeColsIntegrality(
            cols: [0, 0],
            integrality: [VariableType.integer, VariableType.continuous],
          ),
          throwsArgumentError,
        );
        expect(
          () => highs.changeColsCost(cols: [0, 0], cost: [1.0, 2.0]),
          throwsArgumentError,
        );
        expect(
          () => highs.changeColsBounds(
            cols: [0, 0],
            lower: [0.0, 0.0],
            upper: [1.0, 1.0],
          ),
          throwsArgumentError,
        );
        expect(
          () => highs.changeRowsBounds(
            rows: [0, 0],
            lower: [0.0, 0.0],
            upper: [1.0, 1.0],
          ),
          throwsArgumentError,
        );
        expect(() => highs.deleteCols([0, 0]), throwsArgumentError);
        expect(() => highs.deleteRows([0, 0]), throwsArgumentError);

        // Mismatched lengths (including empty indices with non-empty values).
        expect(
          () => highs.changeColsIntegrality(
            cols: [0, 1],
            integrality: [VariableType.integer],
          ),
          throwsArgumentError,
        );
        expect(
          () => highs.changeColsIntegrality(
            cols: const [],
            integrality: [VariableType.integer],
          ),
          throwsArgumentError,
        );
        expect(
          () => highs.changeColsCost(cols: [0, 1], cost: [1.0]),
          throwsArgumentError,
        );
        expect(
          () => highs.changeColsCost(cols: const [], cost: [1.0]),
          throwsArgumentError,
        );
        expect(
          () => highs.changeColsBounds(
            cols: [0, 1],
            lower: [0.0],
            upper: [1.0, 1.0],
          ),
          throwsArgumentError,
        );
        expect(
          () => highs.changeColsBounds(
            cols: [0, 1],
            lower: [0.0, 0.0],
            upper: [1.0],
          ),
          throwsArgumentError,
        );
        expect(
          () => highs.changeRowsBounds(
            rows: [0],
            lower: [0.0, 0.0],
            upper: [1.0],
          ),
          throwsArgumentError,
        );
        expect(
          () => highs.changeRowsBounds(
            rows: [0],
            lower: [0.0],
            upper: [1.0, 1.0],
          ),
          throwsArgumentError,
        );

        // NaN values.
        expect(() => highs.changeColCost(0, double.nan), throwsArgumentError);
        expect(
          () => highs.changeColsCost(cols: [0], cost: [double.nan]),
          throwsArgumentError,
        );
        for (final (lo, hi) in const [(double.nan, 1.0), (0.0, double.nan)]) {
          expect(
            () => highs.changeColBounds(0, lower: lo, upper: hi),
            throwsArgumentError,
          );
          expect(
            () => highs.changeColsBounds(cols: [0], lower: [lo], upper: [hi]),
            throwsArgumentError,
          );
          expect(
            () => highs.changeRowBounds(0, lower: lo, upper: hi),
            throwsArgumentError,
          );
          expect(
            () => highs.changeRowsBounds(rows: [0], lower: [lo], upper: [hi]),
            throwsArgumentError,
          );
        }
      });
    });

    group('warm starting (basis and solution)', () {
      Solver createSampleLp() {
        // min x0 + 2*x1 + 3*x2
        // s.t. x0 + x1 >= 3
        //      x1 + x2 >= 4
        //      x0 + x2 >= 5
        //      x0, x1, x2 >= 0
        // Optimal: x = [2, 1, 3], obj = 2 + 2 + 9 = 13.
        final s = _createSolver(silent: true);
        s.passLp(
          colCost: [1.0, 2.0, 3.0],
          colLower: [0.0, 0.0, 0.0],
          colUpper: [double.infinity, double.infinity, double.infinity],
          rowLower: [3.0, 4.0, 5.0],
          rowUpper: [double.infinity, double.infinity, double.infinity],
          a: Matrix.fromDense([
            [1.0, 1.0, 0.0],
            [0.0, 1.0, 1.0],
            [1.0, 0.0, 1.0],
          ]),
        );
        return s;
      }

      Solver createSampleMip() {
        // max 5*x0 + 4*x1 + 3*x2 + 2*x3
        // s.t. 4*x0 + 3*x1 + 2*x2 + 2*x3 <= 6
        //      x_i in {0, 1}
        // Optimal: x = [1, 0, 1, 0], obj = 8.
        final s = _createSolver(silent: true);
        s.passMip(
          colCost: [5.0, 4.0, 3.0, 2.0],
          colLower: [0.0, 0.0, 0.0, 0.0],
          colUpper: [1.0, 1.0, 1.0, 1.0],
          rowLower: [-double.infinity],
          rowUpper: [6.0],
          a: Matrix.fromDense([
            [4.0, 3.0, 2.0, 2.0],
          ]),
          integrality: List.filled(4, VariableType.integer),
          sense: ObjectiveSense.maximize,
        );
        return s;
      }

      void expectZeroIterWarmStart(Solver s, Basis optimalBasis) {
        s.basis = optimalBasis;
        expect(s.info.basisValidity, isFalse);
        expect(s.basis.colStatus, equals(optimalBasis.colStatus));
        expect(s.basis.rowStatus, equals(optimalBasis.rowStatus));
        _expectOptimal(s, 13.0, [2.0, 1.0, 3.0]);
        expect(s.info.basisValidity, isTrue);
        expect(s.info.simplexIterationCount, equals(0));
      }

      test(
        'basis lifecycle, info.basisValidity, and setLogicalBasis for LP/MIP',
        () {
          final lp = createSampleLp();
          expect(lp.info.basisValidity, isFalse);
          expect(() => lp.basis, throwsA(isA<HighsException>()));

          _expectOptimal(lp, 13.0, [2.0, 1.0, 3.0]);
          expect(lp.info.basisValidity, isTrue);

          final saved = lp.basis;
          expect(saved.colStatus, hasLength(3));
          expect(saved.rowStatus, hasLength(3));
          expect(saved.colStatus, everyElement(equals(BasisStatus.basic)));

          // setLogicalBasis invalidates basis and allows clean re-solve.
          lp.setLogicalBasis();
          expect(lp.info.basisValidity, isFalse);
          expect(() => lp.basis, throwsA(isA<HighsException>()));
          _expectOptimal(lp, 13.0, [2.0, 1.0, 3.0]);
          expect(lp.info.basisValidity, isTrue);

          // Safe on empty model.
          final empty = _createSolver(silent: true);
          expect(() => empty.setLogicalBasis(), returnsNormally);

          // Safe on MIP model; MIP has no valid LP basis after solve.
          final mip = createSampleMip();
          expect(mip.info.basisValidity, isFalse);
          expect(() => mip.setLogicalBasis(), returnsNormally);
          _expectOptimal(mip, 8.0, [1.0, 0.0, 1.0, 0.0]);
          expect(mip.info.basisValidity, isFalse);
          expect(() => mip.basis, throwsA(isA<HighsException>()));
        },
      );

      test('basis setter restores basis for 0-iteration LP warm start', () {
        final s1 = createSampleLp();
        _expectOptimal(s1, 13.0, [2.0, 1.0, 3.0]);
        final optimalBasis = s1.basis;

        // Restore after clearSolver() on same instance.
        s1.clearSolver();
        expect(s1.info.basisValidity, isFalse);
        expectZeroIterWarmStart(s1, optimalBasis);

        // Restore on a fresh Solver with the same LP.
        final s2 = createSampleLp();
        expectZeroIterWarmStart(s2, optimalBasis);
      });

      test(
        'basis setter handles alien bases and 0-col, 0-row, and 0x0 models',
        () {
          // Alien basis (all nonbasic) is repaired by HiGHS to a valid basis
          // with exactly numRow basic variables.
          final lp = createSampleLp();
          lp.basis = Basis(
            colStatus: List.filled(3, BasisStatus.nonbasic),
            rowStatus: List.filled(3, BasisStatus.nonbasic),
          );
          final repaired = lp.basis;
          expect(
            [
              ...repaired.colStatus,
              ...repaired.rowStatus,
            ].where((s) => s == BasisStatus.basic).length,
            equals(3),
          );
          _expectOptimal(lp, 13.0, [2.0, 1.0, 3.0]);

          // 0-col, N-row model (valid and alien basis).
          final zeroCols = _createSolver(silent: true);
          zeroCols.addRows(lower: [-1.0, -2.0], upper: [1.0, 2.0]);
          zeroCols.basis = Basis(
            colStatus: const [],
            rowStatus: [BasisStatus.basic, BasisStatus.basic],
          );
          expect(zeroCols.basis.colStatus, isEmpty);
          expect(
            zeroCols.basis.rowStatus,
            equals([BasisStatus.basic, BasisStatus.basic]),
          );
          zeroCols.basis = Basis(
            colStatus: const [],
            rowStatus: [BasisStatus.nonbasic, BasisStatus.nonbasic],
          );
          expect(
            zeroCols.basis.rowStatus,
            equals([BasisStatus.basic, BasisStatus.basic]),
          );

          // 0-row, N-col model (valid and alien basis repair).
          final zeroRows = _createSolver(silent: true);
          zeroRows.addCols(
            cost: [2.0, -3.0],
            lower: [1.0, 0.0],
            upper: [5.0, 4.0],
          );
          zeroRows.basis = Basis(
            colStatus: [BasisStatus.basic, BasisStatus.basic],
            rowStatus: const [],
          );
          expect(
            zeroRows.basis.colStatus,
            equals([BasisStatus.nonbasic, BasisStatus.nonbasic]),
          );
          zeroRows.basis = Basis(
            colStatus: [BasisStatus.lower, BasisStatus.upper],
            rowStatus: const [],
          );
          expect(
            zeroRows.basis.colStatus,
            equals([BasisStatus.lower, BasisStatus.upper]),
          );
          expect(zeroRows.basis.rowStatus, isEmpty);
          _expectOptimal(zeroRows, -10.0, [1.0, 4.0]);

          // Empty 0x0 model.
          final empty = _createSolver(silent: true);
          empty.basis = Basis(colStatus: const [], rowStatus: const []);
          final emptyBasis = empty.basis;
          expect(emptyBasis.colStatus, isEmpty);
          expect(emptyBasis.rowStatus, isEmpty);
        },
      );

      test('basis setter validates status list lengths', () {
        final lp = createSampleLp();
        expect(
          () => lp.basis = Basis(
            colStatus: [BasisStatus.basic],
            rowStatus: List.filled(3, BasisStatus.basic),
          ),
          throwsArgumentError,
        );
        expect(
          () => lp.basis = Basis(
            colStatus: List.filled(3, BasisStatus.basic),
            rowStatus: [BasisStatus.basic],
          ),
          throwsArgumentError,
        );
      });

      test('solution setter supports primal, dual, combined, full round-trip, '
          'infeasible, and degenerate models', () {
        // Solve LP once to get reference primal and dual solutions.
        final ref = createSampleLp();
        _expectOptimal(ref, 13.0, [2.0, 1.0, 3.0]);
        final refSol = ref.solution;

        // LP with colValue only, rowDual only, both, and full Solution object.
        for (final sol in [
          Solution(colValue: refSol.colValue),
          Solution(rowDual: refSol.rowDual),
          Solution(colValue: refSol.colValue, rowDual: refSol.rowDual),
          refSol,
        ]) {
          final lp = createSampleLp();
          lp.solution = sol;
          _expectOptimal(lp, 13.0, [2.0, 1.0, 3.0]);
        }

        // MIP with feasible and infeasible primal starts (warning, no throw).
        for (final start in [
          [1.0, 0.0, 1.0, 0.0],
          [1.0, 1.0, 1.0, 1.0],
        ]) {
          final mip = createSampleMip();
          expect(
            () => mip.solution = Solution(colValue: start),
            returnsNormally,
          );
          _expectOptimal(mip, 8.0, [1.0, 0.0, 1.0, 0.0]);
        }

        // 0-col, N-row model: rowDual succeeds, empty colDual throws.
        final zeroCols = _createSolver(silent: true);
        zeroCols.addRows(lower: [-1.0, -2.0], upper: [1.0, 2.0]);
        expect(
          () => zeroCols.solution = Solution(rowDual: [0.0, 0.0]),
          returnsNormally,
        );
        expect(
          () => zeroCols.solution = Solution(colDual: const []),
          throwsA(isA<HighsException>()),
        );

        // 0-row, N-col model: colValue succeeds, empty rowDual throws.
        final zeroRows = _createSolver(silent: true);
        zeroRows.addCols(
          cost: [2.0, -3.0],
          lower: [1.0, 0.0],
          upper: [5.0, 4.0],
        );
        expect(
          () => zeroRows.solution = Solution(colValue: [1.0, 4.0]),
          returnsNormally,
        );
        _expectOptimal(zeroRows, -10.0, [1.0, 4.0]);
        expect(
          () => zeroRows.solution = Solution(rowDual: const []),
          throwsA(isA<HighsException>()),
        );

        // Empty 0x0 model: empty dual vectors throw HighsException.
        final empty = _createSolver(silent: true);
        expect(
          () => empty.solution = Solution(colDual: const []),
          throwsA(isA<HighsException>()),
        );
        expect(
          () => empty.solution = Solution(rowDual: const []),
          throwsA(isA<HighsException>()),
        );
      });

      test(
        'solution setter validates empty solution, lengths, and finiteness',
        () {
          final lp = createSampleLp();

          // All empty / null.
          expect(() => lp.solution = Solution(), throwsArgumentError);

          // Length mismatches.
          expect(
            () => lp.solution = Solution(colValue: [1.0, 2.0]),
            throwsArgumentError,
          );
          expect(
            () => lp.solution = Solution(rowValue: [1.0]),
            throwsArgumentError,
          );
          expect(
            () => lp.solution = Solution(colValue: const [], colDual: const []),
            throwsArgumentError,
          );
          expect(
            () => lp.solution = Solution(rowDual: [1.0]),
            throwsArgumentError,
          );

          // Non-finite entries (exhaustiveness covered by util_test.dart).
          expect(
            () => lp.solution = Solution(colValue: [1.0, double.nan, 0.0]),
            throwsArgumentError,
          );
          expect(
            () => lp.solution = Solution(rowValue: [1.0, double.infinity, 0.0]),
            throwsArgumentError,
          );
          expect(
            () => lp.solution = Solution(
              colValue: [1.0, 2.0, 3.0],
              colDual: [0.0, double.nan, 0.0],
            ),
            throwsArgumentError,
          );
          expect(
            () => lp.solution = Solution(rowDual: [0.0, double.infinity, 0.0]),
            throwsArgumentError,
          );
        },
      );

      test(
        'setSparseSolution supports partial MIP starts, empty, and infeasible',
        () {
          // Partial MIP start with unsorted indices.
          final mip = createSampleMip();
          mip.setSparseSolution(cols: [2, 0], values: [1.0, 1.0]);
          _expectOptimal(mip, 8.0, [1.0, 0.0, 1.0, 0.0]);

          // Empty cols and values is a no-op on populated and empty models.
          expect(
            () => mip.setSparseSolution(cols: const [], values: const []),
            returnsNormally,
          );
          final empty = _createSolver(silent: true);
          expect(
            () => empty.setSparseSolution(cols: const [], values: const []),
            returnsNormally,
          );

          // Infeasible partial start returns kHighsStatusWarning (no throw).
          final mipInfeas = createSampleMip();
          expect(
            () => mipInfeas.setSparseSolution(
              cols: [0, 1, 2],
              values: [1.0, 1.0, 1.0],
            ),
            returnsNormally,
          );
          _expectOptimal(mipInfeas, 8.0, [1.0, 0.0, 1.0, 0.0]);
        },
      );

      test('setSparseSolution validates lengths, bounds, duplicates, and '
          'finiteness', () {
        final mip = createSampleMip();

        // Length mismatches (including empty cols with non-empty values).
        expect(
          () => mip.setSparseSolution(cols: [0, 1], values: [1.0]),
          throwsArgumentError,
        );
        expect(
          () => mip.setSparseSolution(cols: const [], values: [1.0]),
          throwsArgumentError,
        );

        // Out-of-range indices.
        expect(
          () => mip.setSparseSolution(cols: [-1], values: [1.0]),
          throwsRangeError,
        );
        expect(
          () => mip.setSparseSolution(cols: [4], values: [1.0]),
          throwsRangeError,
        );

        // Duplicate indices.
        expect(
          () => mip.setSparseSolution(cols: [1, 1], values: [0.0, 1.0]),
          throwsArgumentError,
        );

        // Non-finite value (exhaustiveness covered by util_test.dart).
        expect(
          () => mip.setSparseSolution(cols: [0], values: [double.nan]),
          throwsArgumentError,
        );
      });
    });

    group('file I/O and naming', () {
      Directory createTempDir() {
        final dir = Directory.systemTemp.createTempSync('highs_io_test_');
        addTearDown(() {
          if (dir.existsSync()) {
            dir.deleteSync(recursive: true);
          }
        });
        return dir;
      }

      Solver createNamedLp() {
        // Minimize x + 2*y subject to x + y >= 4, 2*x + y >= 5, x, y >= 0.
        // Optimal: x = 4, y = 0, obj = 4.
        final highs = _createSolver(silent: true);
        highs.passLp(
          colCost: [1.0, 2.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [4.0, 5.0],
          rowUpper: [double.infinity, double.infinity],
          a: Matrix.fromDense([
            [1.0, 1.0],
            [2.0, 1.0],
          ]),
        );
        highs.setModelName('test_lp');
        highs.setColName(0, 'x_var');
        highs.setColName(1, 'y_var');
        highs.setRowName(0, 'c_sum');
        highs.setRowName(1, 'c_weighted');
        return highs;
      }

      Solver createNamedMip() {
        // Maximize 5*x0 + 4*x1 + 3*x2 s.t. 4*x0 + 3*x1 + 2*x2 <= 6, binary.
        // Optimal: x0 = 1, x1 = 0, x2 = 1, obj = 8.
        final highs = _createSolver(silent: true);
        highs.passMip(
          sense: ObjectiveSense.maximize,
          colCost: [5.0, 4.0, 3.0],
          colLower: [0.0, 0.0, 0.0],
          colUpper: [1.0, 1.0, 1.0],
          rowLower: [-double.infinity],
          rowUpper: [6.0],
          a: Matrix.fromDense([
            [4.0, 3.0, 2.0],
          ]),
          integrality: const [
            VariableType.integer,
            VariableType.integer,
            VariableType.integer,
          ],
        );
        highs.setModelName('knapsack');
        highs.setColName(0, 'item0');
        highs.setColName(1, 'item1');
        highs.setColName(2, 'item2');
        highs.setRowName(0, 'capacity');
        return highs;
      }

      test('setModelName writes name to MPS, allows clearing, and rejects '
          'embedded NUL', () {
        final dir = createTempDir();
        final highs = createNamedLp();

        final mpsNamed = '${dir.path}/named.mps';
        highs.writeModel(mpsNamed);
        final namedText = File(mpsNamed).readAsStringSync();
        expect(namedText, contains('NAME'));
        expect(namedText, contains('test_lp'));

        // Empty string clears the model name.
        highs.setModelName('');
        final mpsCleared = '${dir.path}/cleared.mps';
        highs.writeModel(mpsCleared);
        expect(File(mpsCleared).readAsStringSync(), isNot(contains('test_lp')));

        // Embedded NUL is rejected.
        expect(() => highs.setModelName('bad\u0000name'), throwsArgumentError);
      });

      test('column and row naming supports unnamed, partial, full, rename, '
          'delete, and duplicate names', () {
        final highs = _createSolver(silent: true);
        highs.passLp(
          colCost: [1.0, 2.0, 3.0],
          colLower: [0.0, 0.0, 0.0],
          colUpper: [10.0, 10.0, 10.0],
          rowLower: [0.0, 0.0, 0.0],
          rowUpper: [10.0, 10.0, 10.0],
          a: Matrix.fromDense([
            [1.0, 0.0, 0.0],
            [0.0, 1.0, 0.0],
            [0.0, 0.0, 1.0],
          ]),
        );

        void verifyAxis({
          required String prefix,
          required void Function(int, String) setName,
          required String? Function(int) getName,
          required int? Function(String) getByName,
          required void Function(List<int>) deleteIndices,
        }) {
          // Initially unnamed.
          for (var i = 0; i < 3; i++) {
            expect(getName(i), isNull);
          }
          expect(getByName('${prefix}0'), isNull);
          expect(getByName(''), isNull);

          // Partial naming leaves other slots null.
          setName(1, '${prefix}1');
          expect(getName(0), isNull);
          expect(getName(1), equals('${prefix}1'));
          expect(getName(2), isNull);
          expect(getByName('${prefix}1'), equals(1));
          expect(getByName(''), isNull);

          // Full naming and round-trip lookup.
          setName(0, '${prefix}0');
          setName(2, '${prefix}2');
          expect(getName(0), equals('${prefix}0'));
          expect(getName(2), equals('${prefix}2'));
          expect(getByName('${prefix}0'), equals(0));
          expect(getByName('${prefix}2'), equals(2));

          // Renaming updates lookup.
          final renamed = '${prefix}1_renamed';
          setName(1, renamed);
          expect(getName(1), equals(renamed));
          expect(getByName('${prefix}1'), isNull);
          expect(getByName(renamed), equals(1));

          // Deleting shifts indices and updates name lookups.
          deleteIndices([0]);
          expect(getByName('${prefix}0'), isNull);
          expect(getName(0), equals(renamed));
          expect(getByName(renamed), equals(0));
          expect(getName(1), equals('${prefix}2'));
          expect(getByName('${prefix}2'), equals(1));

          // Duplicate names succeed with warning; getByName returns null.
          setName(1, renamed);
          expect(getName(0), equals(renamed));
          expect(getName(1), equals(renamed));
          expect(getByName(renamed), isNull);
        }

        verifyAxis(
          prefix: 'c',
          setName: highs.setColName,
          getName: highs.getColName,
          getByName: highs.getColByName,
          deleteIndices: highs.deleteCols,
        );
        verifyAxis(
          prefix: 'r',
          setName: highs.setRowName,
          getName: highs.getRowName,
          getByName: highs.getRowByName,
          deleteIndices: highs.deleteRows,
        );
      });

      test('column and row naming validates indices, empty, NUL, and 511-byte '
          'UTF-8 limit', () {
        final highs = _createSolver(silent: true);
        highs.addVar(lower: 0.0, upper: 1.0);
        highs.addRow(lower: 0.0, upper: 1.0, indices: [0], values: [1.0]);

        final maxAscii = 'a' * (kHighsMaximumStringLength - 1);

        void verifyValidation({
          required void Function(int, String) setName,
          required String? Function(int) getName,
          required int? Function(String) getByName,
        }) {
          expect(() => setName(-1, 'x'), throwsRangeError);
          expect(() => setName(1, 'x'), throwsRangeError);
          expect(() => getName(-1), throwsRangeError);
          expect(() => getName(1), throwsRangeError);

          expect(() => setName(0, ''), throwsArgumentError);
          expect(() => setName(0, 'a\u0000b'), throwsArgumentError);
          expect(() => getByName('a\u0000b'), throwsArgumentError);

          setName(0, maxAscii);
          expect(getName(0), equals(maxAscii));
          expect(getByName(maxAscii), equals(0));
          expect(() => setName(0, '${maxAscii}a'), throwsArgumentError);
        }

        verifyValidation(
          setName: highs.setColName,
          getName: highs.getColName,
          getByName: highs.getColByName,
        );
        verifyValidation(
          setName: highs.setRowName,
          getName: highs.getRowName,
          getByName: highs.getRowByName,
        );

        // Multi-byte UTF-8: 170 * 3 = 510 bytes accepted; 171 * 3 = 513 bytes
        // rejected.
        final utf8Ok = '€' * 170;
        final utf8TooLong = '€' * 171;
        highs.setColName(0, utf8Ok);
        expect(highs.getColName(0), equals(utf8Ok));
        expect(() => highs.setColName(0, utf8TooLong), throwsArgumentError);
      });

      test(
        'writeModel and readModel round-trip LP in .lp and .mps formats',
        () {
          final dir = createTempDir();
          final original = createNamedLp();

          for (final ext in ['lp', 'mps']) {
            final path = '${dir.path}/model.$ext';
            original.writeModel(path);
            expect(File(path).existsSync(), isTrue);

            final loaded = _createSolver(silent: true);
            loaded.readModel(path);
            expect(loaded.numCol, equals(2));
            expect(loaded.numRow, equals(2));
            expect(loaded.getColName(0), equals('x_var'));
            expect(loaded.getColName(1), equals('y_var'));
            expect(loaded.getColByName('x_var'), equals(0));
            expect(loaded.getColByName('y_var'), equals(1));
            expect(loaded.getRowName(0), equals('c_sum'));
            expect(loaded.getRowName(1), equals('c_weighted'));
            expect(loaded.getRowByName('c_sum'), equals(0));
            expect(loaded.getRowByName('c_weighted'), equals(1));
            _expectOptimal(loaded, 4.0, [4.0, 0.0]);
          }
        },
      );

      test(
        'writeModel and readModel round-trip MIP in .mps and .lp formats',
        () {
          final dir = createTempDir();
          final original = createNamedMip();

          for (final ext in ['mps', 'lp']) {
            final path = '${dir.path}/mip.$ext';
            original.writeModel(path);
            expect(File(path).existsSync(), isTrue);

            final loaded = _createSolver(silent: true);
            loaded.readModel(path);
            expect(loaded.numCol, equals(3));
            expect(loaded.numRow, equals(1));
            for (var i = 0; i < 3; i++) {
              expect(loaded.getColIntegrality(i), equals(VariableType.integer));
              expect(loaded.getColName(i), equals('item$i'));
            }
            expect(loaded.getRowName(0), equals('capacity'));
            _expectOptimal(loaded, 8.0, [1.0, 0.0, 1.0]);
          }
        },
      );

      test('writeModel normalizes unnamed model and reads back cleanly', () {
        final dir = createTempDir();
        final highs = _createSolver(silent: true);
        highs.passLp(
          colCost: [2.0, 3.0],
          colLower: [1.0, 0.0],
          colUpper: [10.0, 10.0],
          rowLower: [3.0],
          rowUpper: [double.infinity],
          a: Matrix.fromDense([
            [1.0, 1.0],
          ]),
        );

        final path = '${dir.path}/unnamed.mps';
        highs.writeModel(path);
        // writeModel normalizes missing names in place on the solver.
        expect(highs.getColName(0), isNotNull);
        expect(highs.getRowName(0), isNotNull);

        final loaded = _createSolver(silent: true);
        loaded.readModel(path);
        expect(loaded.numCol, equals(2));
        expect(loaded.numRow, equals(1));
        expect(loaded.getColName(0), isNotNull);
        expect(loaded.getRowName(0), isNotNull);
        // Min 2*x + 3*y s.t. x + y >= 3, x >= 1, y >= 0 -> x = 3, y = 0, obj 6.
        _expectOptimal(loaded, 6.0, [3.0, 0.0]);
      });

      test('readModel and writeModel handle invalid paths and files', () {
        final dir = createTempDir();
        final highs = createNamedLp();

        // Empty path and embedded NUL.
        expect(() => highs.readModel(''), throwsArgumentError);
        expect(() => highs.readModel('a\u0000.lp'), throwsArgumentError);
        expect(() => highs.writeModel(''), throwsArgumentError);
        expect(() => highs.writeModel('a\u0000.lp'), throwsArgumentError);

        // Nonexistent file.
        expect(
          () => highs.readModel('${dir.path}/missing.lp'),
          throwsA(isA<HighsException>()),
        );

        // Unsupported extensions (.txt, .mps.gz with ZLIB=OFF).
        final txtPath = '${dir.path}/model.txt';
        File(txtPath).writeAsStringSync('not a model');
        expect(() => highs.readModel(txtPath), throwsA(isA<HighsException>()));
        expect(
          () => highs.writeModel('${dir.path}/out.txt'),
          throwsA(isA<HighsException>()),
        );
        expect(
          () => highs.writeModel('${dir.path}/out.mps.gz'),
          throwsA(isA<HighsException>()),
        );

        // Malformed .lp file.
        final badLp = '${dir.path}/malformed.lp';
        File(badLp).writeAsStringSync('Minimize\n  obj: +++ invalid ???\n');
        expect(() => highs.readModel(badLp), throwsA(isA<HighsException>()));
      });

      test('writeSolution and writeSolutionPretty write before and after LP '
          'and MIP runs and normalize unnamed models', () {
        final dir = createTempDir();
        final lp = createNamedLp();

        void expectSolutionsContain(
          Solver solver,
          String prefix,
          List<String> expected,
        ) {
          final rawPath = '${dir.path}/${prefix}_raw.sol';
          final prettyPath = '${dir.path}/${prefix}_pretty.sol';
          solver.writeSolution(rawPath);
          solver.writeSolutionPretty(prettyPath);
          final rawText = File(rawPath).readAsStringSync();
          final prettyText = File(prettyPath).readAsStringSync();
          for (final snippet in expected) {
            expect(rawText, contains(snippet));
            expect(prettyText, contains(snippet));
          }
        }

        // Before run(): writes Not Set status.
        expectSolutionsContain(lp, 'pre', ['Not Set']);

        // After LP run(): contains Optimal and solution values/names.
        expect(lp.run(), equals(ModelStatus.optimal));
        expectSolutionsContain(lp, 'lp', ['Optimal', 'x_var', '4']);

        // After MIP run().
        final mip = createNamedMip();
        expect(mip.run(), equals(ModelStatus.optimal));
        expectSolutionsContain(mip, 'mip', ['Optimal', 'item0']);

        // In-place name normalization on unnamed models for both writers.
        for (final (suffix, write) in [
          ('raw', (Solver s, String p) => s.writeSolution(p)),
          ('pretty', (Solver s, String p) => s.writeSolutionPretty(p)),
        ]) {
          final unnamed = _createSolver(silent: true);
          unnamed.addCol(cost: 1.0, lower: 0.0, upper: 5.0);
          unnamed.addRow(lower: 1.0, indices: [0], values: [1.0]);
          expect(unnamed.getColName(0), isNull);
          expect(unnamed.getRowName(0), isNull);
          expect(unnamed.run(), equals(ModelStatus.optimal));
          write(unnamed, '${dir.path}/unnamed_$suffix.sol');
          expect(unnamed.getColName(0), isNotNull);
          expect(unnamed.getRowName(0), isNotNull);
        }
      });

      test('writeSolution and writeSolutionPretty reject invalid paths', () {
        final dir = createTempDir();
        final highs = createNamedLp();
        final unwritable = '${dir.path}/no_such_dir/sol.txt';

        for (final write in [highs.writeSolution, highs.writeSolutionPretty]) {
          expect(() => write(''), throwsArgumentError);
          expect(() => write('a\u0000.sol'), throwsArgumentError);
          expect(() => write(unwritable), throwsA(isA<HighsException>()));
        }
      });
    });

    group('infeasibility diagnosis (IIS and feasibility relaxation)', () {
      Solver createNonTrivialInfeasibleLp() {
        // x0, x1 >= 0, x2 in [0, 10]
        // r0: x0 + x1 >= 5
        // r1: x0 + x1 <= 2   (conflicts with r0)
        // r2: x2 <= 8        (unrelated)
        final s = _createSolver(silent: true);
        s.passLp(
          colCost: [1.0, 1.0, 1.0],
          colLower: [0.0, 0.0, 0.0],
          colUpper: [double.infinity, double.infinity, 10.0],
          rowLower: [5.0, -double.infinity, -double.infinity],
          rowUpper: [double.infinity, 2.0, 8.0],
          a: Matrix.fromDense([
            [1.0, 1.0, 0.0],
            [1.0, 1.0, 0.0],
            [0.0, 0.0, 1.0],
          ]),
        );
        return s;
      }

      Solver createIntegerOnlyInfeasibleMip() {
        // x0 in {0, 1}, 2*x0 == 1 (LP relaxation x0 = 0.5 is feasible, MIP is
        // infeasible).
        final mip = _createSolver(silent: true);
        mip.passMip(
          colCost: [1.0],
          colLower: [0.0],
          colUpper: [1.0],
          rowLower: [1.0],
          rowUpper: [1.0],
          a: Matrix.fromDense([
            [2.0],
          ]),
          integrality: [VariableType.integer],
        );
        return mip;
      }

      test('getIis detects trivial inconsistent column bounds under default '
          'light strategy', () {
        final highs = _createSolver(silent: true);
        expect(highs.options.iisStrategy, equals(kHighsIisStrategyLight));

        // x0 in [5, 2] (inconsistent), x1 in [0, 10].
        highs.passLp(
          colCost: [1.0, 1.0],
          colLower: [5.0, 0.0],
          colUpper: [2.0, 10.0],
          rowLower: [0.0],
          rowUpper: [10.0],
          a: Matrix.fromDense([
            [1.0, 1.0],
          ]),
        );

        final iis = highs.getIis();
        expect(iis.colIndex, equals([0]));
        expect(iis.colBound, equals([IisBoundStatus.boxed]));
        expect(iis.rowIndex, isEmpty);
        expect(iis.rowBound, isEmpty);
        expect(
          iis.colStatus,
          equals([IisStatus.inConflict, IisStatus.notInConflict]),
        );
        expect(iis.rowStatus, equals([IisStatus.notInConflict]));
      });

      test('getIis diagnoses non-trivial infeasible LP with row/col priority '
          'before and after run', () {
        // Default light strategy does not solve the LP and leaves entries as
        // maybeInConflict.
        final light = createNonTrivialInfeasibleLp();
        final lightIis = light.getIis();
        expect(lightIis.colIndex, isEmpty);
        expect(lightIis.rowIndex, isEmpty);
        expect(
          lightIis.colStatus,
          everyElement(equals(IisStatus.maybeInConflict)),
        );
        expect(
          lightIis.rowStatus,
          everyElement(equals(IisStatus.maybeInConflict)),
        );

        for (final strategy in [
          kHighsIisStrategyFromLpRowPriority,
          kHighsIisStrategyFromLpColPriority,
        ]) {
          for (final runFirst in [false, true]) {
            final s = createNonTrivialInfeasibleLp();
            s.options.iisStrategy = strategy;
            if (runFirst) {
              expect(s.run(), equals(ModelStatus.infeasible));
            }

            final iis = s.getIis();
            // Columns x0, x1 appear in the conflicting rows r0, r1, so they
            // are included in the IIS sub-LP with free bounds (their own
            // bounds are not needed for the conflict).
            expect(iis.colIndex, equals([0, 1]));
            expect(
              iis.colBound,
              equals([IisBoundStatus.free, IisBoundStatus.free]),
            );
            expect(iis.rowIndex, equals([0, 1]));
            expect(
              iis.rowBound,
              equals([IisBoundStatus.lower, IisBoundStatus.upper]),
            );
            expect(
              iis.colStatus,
              equals([
                IisStatus.inConflict,
                IisStatus.inConflict,
                IisStatus.notInConflict,
              ]),
            );
            expect(
              iis.rowStatus,
              equals([
                IisStatus.inConflict,
                IisStatus.inConflict,
                IisStatus.notInConflict,
              ]),
            );
          }
        }

        // Conflict involving both column bounds and a row bound:
        // x0 >= 0, x1 >= 0, x2 in [0, 5], r0: x0 + x1 <= -1, r1: x2 <= 3.
        final colRow = _createSolver(silent: true);
        colRow.options.iisStrategy = kHighsIisStrategyFromLpRowPriority;
        colRow.passLp(
          colCost: [0.0, 0.0, 0.0],
          colLower: [0.0, 0.0, 0.0],
          colUpper: [double.infinity, double.infinity, 5.0],
          rowLower: [-double.infinity, -double.infinity],
          rowUpper: [-1.0, 3.0],
          a: Matrix.fromDense([
            [1.0, 1.0, 0.0],
            [0.0, 0.0, 1.0],
          ]),
        );
        final crIis = colRow.getIis();
        expect(crIis.colIndex, equals([0, 1]));
        expect(
          crIis.colBound,
          equals([IisBoundStatus.lower, IisBoundStatus.lower]),
        );
        expect(crIis.rowIndex, equals([0]));
        expect(crIis.rowBound, equals([IisBoundStatus.upper]));
        expect(
          crIis.colStatus,
          equals([
            IisStatus.inConflict,
            IisStatus.inConflict,
            IisStatus.notInConflict,
          ]),
        );
        expect(
          crIis.rowStatus,
          equals([IisStatus.inConflict, IisStatus.notInConflict]),
        );
      });

      test('getIis handles feasible LP, unbounded LP, and empty 0x0 model', () {
        // Feasible LP -> empty IIS with all notInConflict.
        final feasible = _createSolver(silent: true);
        feasible.options.iisStrategy = kHighsIisStrategyFromLpRowPriority;
        feasible.passLp(
          colCost: [1.0, 2.0],
          colLower: [0.0, 0.0],
          colUpper: [10.0, 10.0],
          rowLower: [1.0],
          rowUpper: [15.0],
          a: Matrix.fromDense([
            [1.0, 1.0],
          ]),
        );
        final feasIis = feasible.getIis();
        expect(feasIis.colIndex, isEmpty);
        expect(feasIis.rowIndex, isEmpty);
        expect(
          feasIis.colStatus,
          equals([IisStatus.notInConflict, IisStatus.notInConflict]),
        );
        expect(feasIis.rowStatus, equals([IisStatus.notInConflict]));

        // Unbounded (but feasible) LP -> empty IIS with all notInConflict.
        final unbounded = _createSolver(silent: true);
        unbounded.options.iisStrategy = kHighsIisStrategyFromLpRowPriority;
        unbounded.passLp(
          colCost: [-1.0],
          colLower: [0.0],
          colUpper: [double.infinity],
          rowLower: [0.0],
          rowUpper: [double.infinity],
          a: Matrix.fromDense([
            [1.0],
          ]),
        );
        expect(unbounded.run(), equals(ModelStatus.unbounded));
        final unbIis = unbounded.getIis();
        expect(unbIis.colIndex, isEmpty);
        expect(unbIis.rowIndex, isEmpty);
        expect(unbIis.colStatus, equals([IisStatus.notInConflict]));
        expect(unbIis.rowStatus, equals([IisStatus.notInConflict]));

        // Empty 0x0 model.
        final empty = _createSolver(silent: true);
        empty.options.iisStrategy = kHighsIisStrategyFromLpRowPriority;
        final emptyIis = empty.getIis();
        expect(emptyIis.colIndex, isEmpty);
        expect(emptyIis.rowIndex, isEmpty);
        expect(emptyIis.colBound, isEmpty);
        expect(emptyIis.rowBound, isEmpty);
        expect(emptyIis.colStatus, isEmpty);
        expect(emptyIis.rowStatus, isEmpty);
      });

      test('getIis safely handles integer-only infeasible MIP', () {
        final mip = createIntegerOnlyInfeasibleMip();
        mip.options.iisStrategy = kHighsIisStrategyFromLpRowPriority;
        expect(mip.run(), equals(ModelStatus.infeasible));

        final iis = mip.getIis();
        // HiGHS LP IIS validation (lpOk) finds the LP relaxation feasible and
        // returns kHighsStatusWarning without populating col_status/row_status;
        // getIis() surfaces null status lists safely.
        expect(iis.colStatus, isNull);
        expect(iis.rowStatus, isNull);
      });

      test('getIis filters dropped free rows when iisTimeLimit expires', () {
        // Free row r2 ([-inf, +inf]) alongside conflicting rows r0, r1 with
        // iisTimeLimit = 0.0: HiGHS may emit kIisBoundStatusDropped (-1) on
        // kHighsStatusWarning before compaction; getIis() must filter it out
        // cleanly without throwing ArgumentError.
        final lp = _createSolver(silent: true);
        lp.options.iisStrategy = kHighsIisStrategyFromLpRowPriority;
        lp.options.iisTimeLimit = 0.0;
        lp.passLp(
          colCost: [1.0, 1.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [5.0, -double.infinity, -double.infinity],
          rowUpper: [double.infinity, 2.0, double.infinity],
          a: Matrix.fromDense([
            [1.0, 1.0],
            [1.0, 1.0],
            [1.0, 0.0],
          ]),
        );

        final iis = lp.getIis();
        expect(iis.rowIndex, isNot(contains(2)));
        expect(iis.rowBound, everyElement(isA<IisBoundStatus>()));
      });

      test('feasibilityRelaxation relaxes global and local RHS/bound penalties '
          'on LP', () {
        // 1. Global RHS penalty:
        // x0 >= 0, x1 >= 0, x2 in [0, 10]
        // r0: x0 + x1 >= 5, r1: x0 + x1 <= 2, r2: x2 <= 8.
        // Min RHS violation is 3.0; with globalRhsPenalty = 2.5 -> obj = 7.5.
        final rhsLp = createNonTrivialInfeasibleLp();
        expect(rhsLp.run(), equals(ModelStatus.infeasible));

        rhsLp.feasibilityRelaxation(globalRhsPenalty: 2.5);
        // Original model and modelStatus are restored.
        expect(rhsLp.numCol, equals(3));
        expect(rhsLp.numRow, equals(3));
        expect(rhsLp.modelStatus, equals(ModelStatus.infeasible));
        expect(rhsLp.objectiveValue, closeTo(7.5, 1e-6));
        final rhsSol = rhsLp.solution;
        expect(rhsSol.colDual, isNull);
        expect(rhsSol.rowDual, isNull);
        expect(rhsSol.rowValue[0], inInclusiveRange(2.0 - 1e-6, 5.0 + 1e-6));
        expect(rhsSol.rowValue[1], closeTo(rhsSol.rowValue[0], 1e-6));
        expect(rhsSol.rowValue[2], lessThanOrEqualTo(8.0 + 1e-6));

        // Re-running still solves the original unrelaxed infeasible LP.
        expect(rhsLp.run(), equals(ModelStatus.infeasible));

        // 2. Local RHS penalty: forbid relaxing r0 (-1.0), penalize r1 by 4.0,
        // forbid relaxing r2 (-1.0) -> must satisfy r0 (x0 + x1 >= 5) and
        // violate r1 (<= 2) by 3.0 -> obj = 12.0, rowValue[0] == rowValue[1]
        // == 5.
        rhsLp.feasibilityRelaxation(
          globalRhsPenalty: 100.0, // overridden by localRhsPenalty
          localRhsPenalty: [-1.0, 4.0, -1.0],
        );
        expect(rhsLp.objectiveValue, closeTo(12.0, 1e-6));
        final localRhsSol = rhsLp.solution;
        expect(localRhsSol.rowValue[0], closeTo(5.0, 1e-6));
        expect(localRhsSol.rowValue[1], closeTo(5.0, 1e-6));

        // 3. Global & local column lower/upper bound penalties:
        // x0 in [5, 10], x1 in [0, 2], r0: x0 + x1 <= 3.
        // Min col bound relaxation: lower x0 from 5 to 3 (violation 2),
        // or lower x1 from 0 to -2 (violation 2).
        final bndLp = _createSolver(silent: true);
        bndLp.passLp(
          colCost: [1.0, 1.0],
          colLower: [5.0, 0.0],
          colUpper: [10.0, 2.0],
          rowLower: [-double.infinity],
          rowUpper: [3.0],
          a: Matrix.fromDense([
            [1.0, 1.0],
          ]),
        );
        expect(bndLp.run(), equals(ModelStatus.infeasible));

        // Relax only lower bounds globally with penalty 3.0 -> obj = 6.0.
        bndLp.feasibilityRelaxation(globalLowerPenalty: 3.0);
        expect(bndLp.modelStatus, equals(ModelStatus.infeasible));
        expect(bndLp.objectiveValue, closeTo(6.0, 1e-6));
        expect(bndLp.solution.rowValue[0], closeTo(3.0, 1e-6));

        // Local lower penalty: only allow x0 lower bound to relax (1.5),
        // forbid x1 lower bound (-1.0) -> x0 = 3, x1 = 0, obj = 3.0.
        bndLp.feasibilityRelaxation(localLowerPenalty: [1.5, -1.0]);
        expect(bndLp.objectiveValue, closeTo(3.0, 1e-6));
        final localLowSol = bndLp.solution;
        expect(localLowSol.colValue[0], closeTo(3.0, 1e-6));
        expect(localLowSol.colValue[1], closeTo(0.0, 1e-6));

        // Global and local upper bound penalties:
        // x0 in [0, 1], x1 in [0, 1], r0: x0 + x1 >= 5.
        // Must increase x0 + x1 by 3.0.
        final ubLp = _createSolver(silent: true);
        ubLp.passLp(
          colCost: [1.0, 1.0],
          colLower: [0.0, 0.0],
          colUpper: [1.0, 1.0],
          rowLower: [5.0],
          rowUpper: [double.infinity],
          a: Matrix.fromDense([
            [1.0, 1.0],
          ]),
        );
        ubLp.feasibilityRelaxation(globalUpperPenalty: 2.0);
        expect(ubLp.objectiveValue, closeTo(6.0, 1e-6));
        expect(ubLp.solution.rowValue[0], closeTo(5.0, 1e-6));

        // Local upper penalty: penalize x0 by 5.0 and x1 by 1.0 -> relax x1
        // to 4.0 (violation 3.0), keep x0 = 1.0, obj = 3.0.
        ubLp.feasibilityRelaxation(localUpperPenalty: [5.0, 1.0]);
        expect(ubLp.objectiveValue, closeTo(3.0, 1e-6));
        final localUpSol = ubLp.solution;
        expect(localUpSol.colValue[0], closeTo(1.0, 1e-6));
        expect(localUpSol.colValue[1], closeTo(4.0, 1e-6));
      });

      test('feasibilityRelaxation preserves MIP integrality and returns 0 on '
          'feasible LP', () {
        // Infeasible MIP: x0 in {0, 1}, 2*x0 == 1.
        // Relaxing RHS with penalty 3.0 must keep x0 integral (0 or 1),
        // giving RHS violation 1.0 and objectiveValue 3.0.
        final mip = createIntegerOnlyInfeasibleMip();
        expect(mip.run(), equals(ModelStatus.infeasible));

        mip.feasibilityRelaxation(globalRhsPenalty: 3.0);
        expect(mip.modelStatus, equals(ModelStatus.infeasible));
        expect(mip.objectiveValue, closeTo(3.0, 1e-4));
        final mipSol = mip.solution;
        expect(mipSol.colDual, isNull);
        expect(mipSol.rowDual, isNull);
        final x0 = mipSol.colValue[0];
        expect((x0 - x0.round()).abs(), lessThan(1e-6));
        expect(x0.round(), anyOf(equals(0), equals(1)));

        // Already-feasible LP -> zero violation.
        final feas = _createSolver(silent: true);
        feas.passLp(
          colCost: [1.0],
          colLower: [0.0],
          colUpper: [10.0],
          rowLower: [2.0],
          rowUpper: [5.0],
          a: Matrix.fromDense([
            [1.0],
          ]),
        );
        expect(feas.run(), equals(ModelStatus.optimal));
        feas.feasibilityRelaxation(globalRhsPenalty: 1.0);
        expect(feas.modelStatus, equals(ModelStatus.optimal));
        expect(feas.objectiveValue, closeTo(0.0, 1e-6));
        expect(
          feas.solution.colValue[0],
          inInclusiveRange(2.0 - 1e-6, 5.0 + 1e-6),
        );
      });

      test(
        'feasibilityRelaxation validates penalties, lengths, and empty axes',
        () {
          final lp = createNonTrivialInfeasibleLp(); // 3 cols, 3 rows

          // All penalties disabled (default null or all-negative local lists)
          // -> HighsException with the original model left intact.
          expect(
            () => lp.feasibilityRelaxation(),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => lp.feasibilityRelaxation(
              globalRhsPenalty: 1.0,
              localRhsPenalty: [-1.0, -1.0, -1.0],
            ),
            throwsA(isA<HighsException>()),
          );
          expect(
            () =>
                lp.feasibilityRelaxation(localLowerPenalty: [-1.0, -1.0, -1.0]),
            throwsA(isA<HighsException>()),
          );
          expect(lp.numCol, equals(3));
          expect(lp.numRow, equals(3));
          expect(lp.run(), equals(ModelStatus.infeasible));

          // Negative, NaN, and infinite global penalties throw ArgumentError
          // (including when an earlier axis is already valid).
          for (final bad in [
            -1.0,
            -double.infinity,
            double.nan,
            double.infinity,
          ]) {
            expect(
              () => lp.feasibilityRelaxation(globalLowerPenalty: bad),
              throwsArgumentError,
            );
            expect(
              () => lp.feasibilityRelaxation(
                globalLowerPenalty: 1.0,
                globalUpperPenalty: bad,
              ),
              throwsArgumentError,
            );
            expect(
              () => lp.feasibilityRelaxation(
                globalLowerPenalty: 1.0,
                globalRhsPenalty: bad,
              ),
              throwsArgumentError,
            );
          }

          // NaN and +infinity local penalties throw ArgumentError.
          for (final bad in [double.nan, double.infinity]) {
            expect(
              () =>
                  lp.feasibilityRelaxation(localLowerPenalty: [1.0, bad, 0.0]),
              throwsArgumentError,
            );
            expect(
              () =>
                  lp.feasibilityRelaxation(localUpperPenalty: [1.0, bad, 0.0]),
              throwsArgumentError,
            );
            expect(
              () => lp.feasibilityRelaxation(localRhsPenalty: [1.0, bad, 0.0]),
              throwsArgumentError,
            );
          }

          // Mismatched local penalty lengths.
          expect(
            () => lp.feasibilityRelaxation(localLowerPenalty: [1.0, 1.0]),
            throwsArgumentError,
          );
          expect(
            () => lp.feasibilityRelaxation(localUpperPenalty: [1.0]),
            throwsArgumentError,
          );
          expect(
            () =>
                lp.feasibilityRelaxation(localRhsPenalty: [1.0, 1.0, 1.0, 1.0]),
            throwsArgumentError,
          );

          // 0-row model with only RHS penalty -> no relaxable bound.
          final noRows = _createSolver(silent: true);
          noRows.addCol(cost: 1.0, lower: 0.0, upper: 1.0);
          expect(
            () => noRows.feasibilityRelaxation(globalRhsPenalty: 1.0),
            throwsA(isA<HighsException>()),
          );
          expect(noRows.numCol, equals(1));
          expect(noRows.numRow, equals(0));
          expect(noRows.run(), equals(ModelStatus.optimal));

          // 0-col model with only column penalty -> no relaxable bound.
          final noCols = _createSolver(silent: true);
          noCols.addRow(lower: 1.0, upper: 2.0);
          expect(
            () => noCols.feasibilityRelaxation(globalLowerPenalty: 1.0),
            throwsA(isA<HighsException>()),
          );
          expect(noCols.numCol, equals(0));
          expect(noCols.numRow, equals(1));

          // Empty 0x0 model -> no relaxable bound even with global penalties.
          final empty = _createSolver(silent: true);
          expect(
            () => empty.feasibilityRelaxation(
              globalLowerPenalty: 1.0,
              globalUpperPenalty: 1.0,
              globalRhsPenalty: 1.0,
            ),
            throwsA(isA<HighsException>()),
          );
          expect(empty.numCol, equals(0));
          expect(empty.numRow, equals(0));
        },
      );

      test(
        'feasibilityRelaxation throws HighsException and restores model when '
        'partial relaxation remains infeasible',
        () {
          // 0 <= x <= 1, row 0: x >= 2, row 1: x >= 3.
          // Relaxing only row 0 leaves row 1 conflicting with 0 <= x <= 1.
          final lp = _createSolver(silent: true);
          lp.passLp(
            colCost: [2.0],
            colLower: [0.0],
            colUpper: [1.0],
            rowLower: [2.0, 3.0],
            rowUpper: [double.infinity, double.infinity],
            a: Matrix.fromDense([
              [1.0],
              [1.0],
            ]),
          );
          expect(lp.run(), equals(ModelStatus.infeasible));

          expect(
            () => lp.feasibilityRelaxation(localRhsPenalty: [1.0, -1.0]),
            throwsA(isA<HighsException>()),
          );

          // Original model dimensions, status, bounds, and costs are restored,
          // and no bogus primal solution is exposed.
          expect(lp.numCol, equals(1));
          expect(lp.numRow, equals(2));
          expect(lp.numNz, equals(2));
          expect(lp.modelStatus, equals(ModelStatus.infeasible));
          expect(() => lp.solution, throwsA(isA<HighsException>()));

          // Subsequent run() and full relaxation still solve the original model
          // (proving colUpper == 1.0 and rowLower == [2.0, 3.0]).
          expect(lp.run(), equals(ModelStatus.infeasible));
          lp.feasibilityRelaxation(globalRhsPenalty: 1.0);
          expect(lp.objectiveValue, closeTo(3.0, 1e-6));
          expect(lp.solution.colValue[0], closeTo(1.0, 1e-6));

          // Making rows feasible and maximizing confirms colCost == 2.0 and
          // colUpper == 1.0 were restored (not left zeroed or freed).
          lp.changeRowBounds(0, lower: 0.0, upper: 10.0);
          lp.changeRowBounds(1, lower: 0.0, upper: 10.0);
          lp.objectiveSense = ObjectiveSense.maximize;
          expect(lp.run(), equals(ModelStatus.optimal));
          expect(lp.solution.colValue[0], closeTo(1.0, 1e-6));
          expect(lp.objectiveValue, closeTo(2.0, 1e-6));
        },
      );

      test(
        'feasibilityRelaxation does not poison subsequent getIis() calls',
        () {
          final lp = createNonTrivialInfeasibleLp();
          expect(lp.run(), equals(ModelStatus.infeasible));

          lp.feasibilityRelaxation(globalRhsPenalty: 1.0);
          expect(lp.objectiveValue, greaterThan(0.0));

          lp.options.iisStrategy = kHighsIisStrategyFromLpRowPriority;
          final iis = lp.getIis();
          expect(iis.rowIndex, isNotEmpty);
          expect(iis.rowIndex, containsAll([0, 1]));
          expect(iis.rowStatus![0], equals(IisStatus.inConflict));
          expect(iis.rowStatus![1], equals(IisStatus.inConflict));
        },
      );
    });

    group('quadratic programming (passHessian, clearHessian, passModel)', () {
      // Base linear part for 2-variable QP:
      //   min  0.5 * x^T * [[2, 1], [1, 2]] * x - 4*x0 - 5*x1
      //   s.t. x0 + x1 >= 4, x0 >= 0, x1 >= 0
      // Optimal solution: x = [1.5, 2.5], obj = -6.25.
      final aBase = Matrix.fromDense([
        [1.0, 1.0],
      ]);
      const costBase = [-4.0, -5.0];
      const colLowerBase = [0.0, 0.0];
      const colUpperBase = [double.infinity, double.infinity];
      const rowLowerBase = [4.0];
      const rowUpperBase = [double.infinity];

      final qTriangular = Matrix.fromDense([
        [2.0, 0.0],
        [1.0, 2.0],
      ]);
      final qSquare = Matrix.fromDense([
        [2.0, 1.0],
        [1.0, 2.0],
      ]);

      Solver createBaseLp() {
        final highs = _createSolver(silent: true);
        highs.passLp(
          colCost: costBase,
          colLower: colLowerBase,
          colUpper: colUpperBase,
          rowLower: rowLowerBase,
          rowUpper: rowUpperBase,
          a: aBase,
        );
        return highs;
      }

      void passBaseModel(
        Solver highs, {
        Matrix? a,
        Matrix? hessian,
        HessianFormat hessianFormat = HessianFormat.square,
        List<VariableType>? integrality,
      }) {
        highs.passModel(
          colCost: costBase,
          colLower: colLowerBase,
          colUpper: colUpperBase,
          rowLower: rowLowerBase,
          rowUpper: rowUpperBase,
          a: a ?? aBase,
          hessian: hessian,
          hessianFormat: hessianFormat,
          integrality: integrality,
        );
      }

      test('hessianNumNz tracks zero diagonals and clears properly', () {
        final highs = _createSolver(silent: true);
        expect(highs.hessianNumNz, equals(0));
        // 0-column model accepts 0x0 passHessian and 0x0 passModel.
        highs.passHessian(Matrix.zeros(0, 0));
        expect(highs.hessianNumNz, equals(0));
        highs.passModel(
          colCost: const [],
          colLower: const [],
          colUpper: const [],
          rowLower: const [],
          rowUpper: const [],
          a: Matrix.zeros(0, 0),
          hessian: Matrix.zeros(0, 0),
        );
        expect(highs.hessianNumNz, equals(0));

        highs.passLp(
          colCost: [0.0, 0.0, 0.0],
          colLower: [0.0, 0.0, 0.0],
          colUpper: [1.0, 1.0, 1.0],
          rowLower: const [],
          rowUpper: const [],
          a: Matrix.zeros(0, 3),
        );
        expect(highs.hessianNumNz, equals(0));

        // Single nonzero at (2, 2): HiGHS inserts explicit 0.0 diagonals for
        // columns 0 and 1, yielding 3 stored Hessian nonzeros.
        final qSingle = Matrix.fromDense([
          [0.0, 0.0, 0.0],
          [0.0, 0.0, 0.0],
          [0.0, 0.0, 2.0],
        ]);
        highs.passHessian(qSingle);
        expect(highs.hessianNumNz, equals(3));

        // Clearing via 0x0 matrix resets hessianNumNz to 0.
        highs.passHessian(Matrix.zeros(0, 0));
        expect(highs.hessianNumNz, equals(0));

        // Re-populate and clear via all-zero NxN matrix.
        highs.passHessian(qSingle);
        expect(highs.hessianNumNz, equals(3));
        highs.passHessian(Matrix.zeros(3, 3));
        expect(highs.hessianNumNz, equals(0));

        // Explicit 0.0 stored in Matrix.fromCsc is stripped by HiGHS.
        highs.passHessian(qSingle);
        expect(highs.hessianNumNz, equals(3));
        highs.passHessian(
          Matrix.fromCsc(
            rows: 3,
            cols: 3,
            colPointers: [0, 1, 1, 1],
            rowIndices: [0],
            values: [0.0],
          ),
        );
        expect(highs.hessianNumNz, equals(0));

        // Re-populate and clear via clearModel().
        highs.passHessian(qSingle);
        expect(highs.hessianNumNz, equals(3));
        highs.clearModel();
        expect(highs.hessianNumNz, equals(0));
      });

      test('clearHessian restores linear objective on a solved QP', () {
        final highs = _createSolver(silent: true);
        highs.passModel(
          colCost: costBase,
          colLower: colLowerBase,
          colUpper: const [3.0, 3.0],
          rowLower: rowLowerBase,
          rowUpper: rowUpperBase,
          a: aBase,
          hessian: qSquare,
        );
        expect(highs.hessianNumNz, equals(3));
        _expectOptimal(highs, -6.25, [1.5, 2.5]);

        highs.clearHessian();
        expect(highs.hessianNumNz, equals(0));
        // Without the quadratic term, min -4*x0 - 5*x1 s.t. x <= 3 hits [3, 3].
        _expectOptimal(highs, -27.0, [3.0, 3.0]);
      });

      test('solves convex QP via passLp + passHessian in square and triangular '
          'formats', () {
        final variants = [
          (qSquare, HessianFormat.square),
          (qTriangular, HessianFormat.triangular),
          // Upper-triangular entry in triangular format: HiGHS warns,
          // transposes (0, 1) into (1, 0), and sums it with (1, 0).
          (
            Matrix.fromDense([
              [2.0, 0.6],
              [0.4, 2.0],
            ]),
            HessianFormat.triangular,
          ),
        ];
        for (final (q, format) in variants) {
          final highs = createBaseLp();
          if (format == HessianFormat.square) {
            highs.passHessian(q);
          } else {
            highs.passHessian(q, format: format);
          }
          expect(highs.hessianNumNz, equals(3));
          _expectOptimal(highs, -6.25, [1.5, 2.5]);
        }
      });

      test(
        'sorts unsorted CSC Hessian columns in passHessian and passModel',
        () {
          // Column 0 has row indices [1, 0] (off-diagonal before diagonal).
          final unsorted = Matrix.fromCsc(
            rows: 2,
            cols: 2,
            colPointers: [0, 2, 3],
            rowIndices: [1, 0, 1],
            values: [1.0, 2.0, 2.0],
          );

          final viaPassHessian = createBaseLp();
          viaPassHessian.passHessian(
            unsorted,
            format: HessianFormat.triangular,
          );
          expect(viaPassHessian.hessianNumNz, equals(3));
          _expectOptimal(viaPassHessian, -6.25, [1.5, 2.5]);

          final viaPassModel = _createSolver(silent: true);
          passBaseModel(
            viaPassModel,
            hessian: unsorted,
            hessianFormat: HessianFormat.triangular,
          );
          expect(viaPassModel.hessianNumNz, equals(3));
          _expectOptimal(viaPassModel, -6.25, [1.5, 2.5]);
        },
      );

      test('solves QP via passModel with square, rowwise A, and zero Hessian', () {
        // Default HessianFormat.square with colwise A.
        final withQ = _createSolver(silent: true);
        passBaseModel(withQ, hessian: qSquare);
        expect(withQ.hessianNumNz, equals(3));
        _expectOptimal(withQ, -6.25, [1.5, 2.5]);

        // Rowwise (CSR) constraint matrix A paired with colwise (CSC) Hessian.
        final withRowwiseA = _createSolver(silent: true);
        passBaseModel(
          withRowwiseA,
          a: Matrix.fromDense([
            [1.0, 1.0],
          ], format: MatrixFormat.rowwise),
          hessian: qSquare,
        );
        expect(withRowwiseA.hessianNumNz, equals(3));
        _expectOptimal(withRowwiseA, -6.25, [1.5, 2.5]);

        // passModel with all-zero NxN hessian solves as an LP with 0 nnz.
        final lpZero = _createSolver(silent: true);
        lpZero.passModel(
          colCost: [2.0, 3.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [4.0],
          rowUpper: [double.infinity],
          a: aBase,
          hessian: Matrix.zeros(2, 2),
        );
        expect(lpZero.hessianNumNz, equals(0));
        _expectOptimal(lpZero, 8.0, [4.0, 0.0]);
      });

      test(
        'supports partial-dimension passHessian (hessian.cols < numCol)',
        () {
          for (final (q, format) in [
            (qSquare, HessianFormat.square),
            (qTriangular, HessianFormat.triangular),
          ]) {
            final highs = _createSolver(silent: true);
            highs.passLp(
              colCost: [-4.0, -5.0, -10.0],
              colLower: [0.0, 0.0, 0.0],
              colUpper: [double.infinity, double.infinity, 1.0],
              rowLower: [5.0],
              rowUpper: [double.infinity],
              a: Matrix.fromDense([
                [1.0, 1.0, 1.0],
              ]),
            );
            // 2x2 Hessian on a 3-column model: HiGHS auto-pads column 2 with a
            // 0.0 diagonal entry (3 + 1 = 4 stored Hessian nonzeros).
            highs.passHessian(q, format: format);
            expect(highs.hessianNumNz, equals(4));
            _expectOptimal(highs, -16.25, [1.5, 2.5, 1.0]);
          }
        },
      );

      test('solves concave maximize QP with non-zero offset', () {
        final highs = _createSolver(silent: true);
        highs.passModel(
          colCost: [4.0, 5.0],
          colLower: colLowerBase,
          colUpper: colUpperBase,
          rowLower: rowLowerBase,
          rowUpper: rowUpperBase,
          a: aBase,
          hessian: Matrix.fromDense([
            [-2.0, -1.0],
            [-1.0, -2.0],
          ]),
          sense: ObjectiveSense.maximize,
          offset: 10.0,
        );
        _expectOptimal(highs, 16.25, [1.5, 2.5]);
      });

      test('rejects invalid Hessian matrices and non-convex QPs', () {
        final highs = createBaseLp();

        // Check wiring of checkHessian on both passHessian and passModel.
        final rowwise = Matrix.fromDense([
          [2.0, 1.0],
          [1.0, 2.0],
        ], format: MatrixFormat.rowwise);
        expect(() => highs.passHessian(rowwise), throwsArgumentError);
        expect(
          () => passBaseModel(highs, hessian: rowwise),
          throwsArgumentError,
        );
        expect(
          () => highs.passHessian(Matrix.zeros(3, 3)),
          throwsArgumentError,
        );
        expect(
          () => passBaseModel(highs, hessian: Matrix.zeros(1, 1)),
          throwsArgumentError,
        );

        // Asymmetric HessianFormat.square (default) rejected by HiGHS.
        final asymmetric = Matrix.fromDense([
          [2.0, 1.0],
          [0.0, 2.0],
        ]);
        expect(
          () => highs.passHessian(asymmetric),
          throwsA(isA<HighsException>()),
        );
        expect(
          () => passBaseModel(highs, hessian: asymmetric),
          throwsA(isA<HighsException>()),
        );

        // Non-convex (wrong-sign diagonal) fails on run().
        final badDiag = _createSolver(silent: true);
        passBaseModel(
          badDiag,
          hessian: Matrix.fromDense([
            [-2.0, 0.0],
            [0.0, 2.0],
          ]),
        );
        expect(() => badDiag.run(), throwsA(isA<HighsException>()));

        // Indefinite off-diagonal (eigenvalues 3 and -1) fails on run() when
        // both variables are free in the reduced Hessian.
        final indefinite = _createSolver(silent: true);
        indefinite.passModel(
          colCost: const [-1.0, -1.0],
          colLower: const [0.0, 0.0],
          colUpper: const [10.0, 10.0],
          rowLower: const [],
          rowUpper: const [],
          a: Matrix.zeros(0, 2),
          hessian: Matrix.fromDense([
            [1.0, 2.0],
            [2.0, 1.0],
          ]),
        );
        expect(() => indefinite.run(), throwsA(isA<HighsException>()));
      });

      test('MIQP fails on run() unless solveRelaxation is enabled', () {
        final highs = _createSolver(silent: true);
        passBaseModel(
          highs,
          hessian: qSquare,
          integrality: const [VariableType.integer, VariableType.continuous],
        );
        expect(() => highs.run(), throwsA(isA<HighsException>()));

        highs.options.advanced.solveRelaxation = true;
        _expectOptimal(highs, -6.25, [1.5, 2.5]);
      });
    });

    group('multi-objective optimization', () {
      Solver createTwoVarLp() {
        final highs = _createSolver(silent: true);
        highs.passLp(
          colCost: const [0.0, 0.0],
          colLower: const [0.0, 0.0],
          colUpper: const [10.0, 10.0],
          rowLower: const [4.0, -double.infinity],
          rowUpper: const [double.infinity, 10.0],
          a: Matrix.fromDense([
            [1.0, 1.0],
            [1.0, 1.0],
          ]),
        );
        return highs;
      }

      test('blended LP via addLinearObjective and passLinearObjectives', () {
        // Blended sum: 2*(x0 + 2*x1 + 3) + (-1)*(x0 + 1) = x0 + 4*x1 + 5.
        // Duplicate priorities are permitted in blended mode.
        final obj1 = LinearObjective(
          weight: 2.0,
          offset: 3.0,
          coefficients: const [1.0, 2.0],
          priority: 5,
        );
        final obj2 = LinearObjective(
          weight: -1.0,
          offset: 1.0,
          coefficients: const [1.0, 0.0],
          priority: 5,
        );

        final viaAdd = createTwoVarLp();
        expect(viaAdd.options.blendMultiObjectives, isTrue);
        viaAdd.addLinearObjective(obj1);
        viaAdd.addLinearObjective(obj2);
        _expectOptimal(viaAdd, 9.0, [4.0, 0.0]);
        final addSol = viaAdd.solution;
        expect(addSol.colDual, isNotNull);
        expect(addSol.rowDual, isNotNull);
        expect(addSol.rowValue, hasLength(2));
        expect(addSol.rowValue[0], closeTo(4.0, 1e-6));

        // passLinearObjectives replaces any previously added objectives.
        final viaPass = createTwoVarLp();
        viaPass.addLinearObjective(
          LinearObjective(weight: 1.0, coefficients: const [100.0, 1.0]),
        );
        viaPass.passLinearObjectives([obj1, obj2]);
        _expectOptimal(viaPass, 9.0, [4.0, 0.0]);
        expect(viaPass.solution.colDual, isNotNull);
        expect(viaPass.solution.rowDual, isNotNull);
      });

      Solution expectLexOptimal(Solver highs, List<double> expectedColValue) {
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, equals(0.0));
        final sol = highs.solution;
        expect(sol.colValue, hasLength(expectedColValue.length));
        for (var i = 0; i < expectedColValue.length; i++) {
          expect(sol.colValue[i], closeTo(expectedColValue[i], 1e-6));
        }
        expect(sol.rowValue, hasLength(highs.numRow));
        expect(sol.colDual, isNull);
        expect(sol.rowDual, isNull);
        return sol;
      }

      test(
        'lexicographic LP respects priorities, tolerances, and 0-row models',
        () {
          // Stage 1 (priority 10, passed second): min x0 + x1 -> z1* = 4.
          // Stage 2 (priority -5, negative): max x0 (weight 0.0 maximizes!).
          // With absTolerance = 2.0, x0 + x1 <= 6 -> x0 = 6, x1 = 0.
          final absLp = createTwoVarLp();
          absLp.options.blendMultiObjectives = false;
          absLp.passLinearObjectives([
            LinearObjective(
              weight: 0.0,
              coefficients: const [1.0, 0.0],
              priority: -5,
            ),
            LinearObjective(
              weight: 1.0,
              coefficients: const [1.0, 1.0],
              absTolerance: 2.0,
              priority: 10,
            ),
          ]);
          final absSol = expectLexOptimal(absLp, [6.0, 0.0]);
          expect(absSol.rowValue[0], closeTo(6.0, 1e-6));
          expect(absSol.rowValue[1], closeTo(6.0, 1e-6));

          // relTolerance = 0.25 on z1* = 4 allows degradation 1.0 -> x0 = 5.
          // Also verifies tighter tolerance wins when both abs and rel >= 0.
          final relLp = createTwoVarLp();
          relLp.options.blendMultiObjectives = false;
          relLp.passLinearObjectives([
            LinearObjective(
              weight: 1.0,
              coefficients: const [1.0, 1.0],
              absTolerance: 2.0,
              relTolerance: 0.25,
              priority: 2,
            ),
            LinearObjective(
              weight: -1.0,
              coefficients: const [1.0, 0.0],
              priority: 1,
            ),
          ]);
          expectLexOptimal(relLp, [5.0, 0.0]);

          // 0-row 2-objective lexicographic model returns an empty rowValue.
          final zeroRow = _createSolver(silent: true);
          zeroRow.options.blendMultiObjectives = false;
          zeroRow.passLp(
            colCost: const [0.0, 0.0],
            colLower: const [0.0, 0.0],
            colUpper: const [5.0, 5.0],
            rowLower: const [],
            rowUpper: const [],
            a: Matrix.zeros(0, 2),
          );
          zeroRow.passLinearObjectives([
            LinearObjective(
              weight: 1.0,
              coefficients: const [1.0, 1.0],
              absTolerance: 1.0,
              priority: 2,
            ),
            LinearObjective(
              weight: -1.0,
              coefficients: const [1.0, 0.0],
              priority: 1,
            ),
          ]);
          final zeroSol = expectLexOptimal(zeroRow, [1.0, 0.0]);
          expect(zeroSol.rowValue, isEmpty);
        },
      );

      test('lexicographic MIP with binary variables', () {
        final highs = _createSolver(silent: true);
        highs.options.blendMultiObjectives = false;
        highs.passMip(
          colCost: const [0.0, 0.0, 0.0],
          colLower: const [0.0, 0.0, 0.0],
          colUpper: const [1.0, 1.0, 1.0],
          rowLower: const [-double.infinity],
          rowUpper: const [2.0],
          a: Matrix.fromDense([
            [1.0, 1.0, 1.0],
          ]),
          integrality: const [
            VariableType.integer,
            VariableType.integer,
            VariableType.integer,
          ],
        );
        // Priority 2: maximize x0 + x1 + x2 -> 2.
        // Priority 1: minimize 10*x0 + 2*x1 + 5*x2 -> x1 = x2 = 1, x0 = 0.
        highs.addLinearObjective(
          LinearObjective(
            weight: -1.0,
            coefficients: const [1.0, 1.0, 1.0],
            absTolerance: 0.0,
            priority: 2,
          ),
        );
        highs.addLinearObjective(
          LinearObjective(
            weight: 1.0,
            coefficients: const [10.0, 2.0, 5.0],
            priority: 1,
          ),
        );
        final sol = expectLexOptimal(highs, [0.0, 1.0, 1.0]);
        expect(sol.rowValue[0], closeTo(2.0, 1e-6));
      });

      test('clearLinearObjectives and passLinearObjectives([]) behavior', () {
        final highs = createTwoVarLp();
        // No-op when no multi-objectives are set.
        highs.clearLinearObjectives();

        // passLinearObjectives([]) clears previously set objectives.
        highs.addLinearObjective(
          LinearObjective(weight: 1.0, coefficients: const [1.0, 5.0]),
        );
        highs.passLinearObjectives(const []);
        highs.changeColsCost(cols: const [0, 1], cost: const [5.0, 1.0]);
        _expectOptimal(highs, 4.0, [0.0, 4.0]);

        // clearLinearObjectives after a lexicographic solve preserves the
        // cached solution.
        highs.options.blendMultiObjectives = false;
        highs.passLinearObjectives([
          LinearObjective(
            weight: 1.0,
            coefficients: const [1.0, 1.0],
            absTolerance: 1.0,
            priority: 2,
          ),
          LinearObjective(
            weight: -1.0,
            coefficients: const [1.0, 0.0],
            priority: 1,
          ),
        ]);
        expectLexOptimal(highs, [5.0, 0.0]);
        highs.clearLinearObjectives();
        final cached = highs.solution;
        expect(cached.colValue[0], closeTo(5.0, 1e-6));
        expect(cached.colValue[1], closeTo(0.0, 1e-6));
        expect(cached.rowValue, hasLength(highs.numRow));

        // Re-solving single-objective LP afterward restores duals.
        highs.objectiveSense = ObjectiveSense.minimize;
        highs.objectiveOffset = 0.0;
        highs.changeColsCost(cols: const [0, 1], cost: const [1.0, 3.0]);
        _expectOptimal(highs, 4.0, [4.0, 0.0]);
        expect(highs.solution.colDual, isNotNull);
      });

      test('3-objective lexicographic LP solve', () {
        final highs = createTwoVarLp();
        highs.options.blendMultiObjectives = false;
        highs.passLinearObjectives([
          LinearObjective(
            weight: 1.0,
            coefficients: const [1.0, 1.0],
            absTolerance: 2.0,
            priority: 3,
          ),
          LinearObjective(
            weight: -1.0,
            coefficients: const [1.0, 0.0],
            absTolerance: 1.0,
            priority: 2,
          ),
          LinearObjective(
            weight: 1.0,
            coefficients: const [0.0, 1.0],
            priority: 1,
          ),
        ]);
        final sol = expectLexOptimal(highs, [6.0, 0.0]);
        expect(sol.rowValue[0], closeTo(6.0, 1e-6));
        expect(sol.rowValue[1], closeTo(6.0, 1e-6));
      });

      test('validates dimensions, lexicographic priorities, and QP errors', () {
        final highs = createTwoVarLp();

        // Coefficient length mismatch.
        expect(
          () => highs.addLinearObjective(
            LinearObjective(weight: 1.0, coefficients: const [1.0]),
          ),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.name,
              'name',
              'objective.coefficients',
            ),
          ),
        );
        expect(
          () => highs.passLinearObjectives([
            LinearObjective(weight: 1.0, coefficients: const [1.0, 2.0]),
            LinearObjective(weight: 1.0, coefficients: const [1.0, 2.0, 3.0]),
          ]),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.name,
              'name',
              'objectives[1].coefficients',
            ),
          ),
        );

        // Duplicate priorities in lexicographic mode:
        // passLinearObjectives rejects upfront without clobbering existing
        // objectives.
        highs.options.blendMultiObjectives = false;
        highs.passLinearObjectives([
          LinearObjective(
            weight: 1.0,
            coefficients: const [1.0, 1.0],
            absTolerance: 0.0,
            priority: 2,
          ),
          LinearObjective(
            weight: -1.0,
            coefficients: const [1.0, 0.0],
            priority: 1,
          ),
        ]);
        expect(
          () => highs.passLinearObjectives([
            LinearObjective(
              weight: 1.0,
              coefficients: const [1.0, 0.0],
              priority: 7,
            ),
            LinearObjective(
              weight: 1.0,
              coefficients: const [0.0, 1.0],
              priority: 7,
            ),
          ]),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.name,
              'name',
              'objectives[1].priority',
            ),
          ),
        );
        // Existing objectives remain intact and solve properly.
        expectLexOptimal(highs, [4.0, 0.0]);

        // addLinearObjective with duplicate priority in lexicographic mode
        // fails via HiGHS.
        expect(
          () => highs.addLinearObjective(
            LinearObjective(
              weight: 1.0,
              coefficients: const [0.0, 1.0],
              priority: 2,
            ),
          ),
          throwsA(isA<HighsException>()),
        );

        // Duplicate priorities added while blended fail on run() once switched
        // to lexicographic mode.
        final toggled = createTwoVarLp();
        toggled.passLinearObjectives([
          LinearObjective(
            weight: 1.0,
            coefficients: const [1.0, 0.0],
            priority: 3,
          ),
          LinearObjective(
            weight: 1.0,
            coefficients: const [0.0, 1.0],
            priority: 3,
          ),
        ]);
        toggled.options.blendMultiObjectives = false;
        expect(() => toggled.run(), throwsA(isA<HighsException>()));

        // Multi-objectives are rejected on models with a quadratic Hessian,
        // and passLinearObjectives resets native/Dart objective state on error.
        final qp = createTwoVarLp();
        qp.passHessian(
          Matrix.fromDense([
            [2.0, 0.0],
            [0.0, 2.0],
          ]),
        );
        expect(
          () => qp.addLinearObjective(
            LinearObjective(weight: 1.0, coefficients: const [1.0, 1.0]),
          ),
          throwsA(isA<HighsException>()),
        );
        expect(
          () => qp.passLinearObjectives([
            LinearObjective(weight: 1.0, coefficients: const [1.0, 1.0]),
          ]),
          throwsA(isA<HighsException>()),
        );
        // Clearing Hessian and solving uses the single LP objective cleanly.
        qp.clearHessian();
        qp.changeColsCost(cols: const [0, 1], cost: const [3.0, 1.0]);
        _expectOptimal(qp, 4.0, [0.0, 4.0]);
        expect(qp.solution.colDual, isNotNull);
      });
    });
  });
}
