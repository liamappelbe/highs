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
      expect(() => highs.setBoolOption('output_flag', false), throwsStateError);
      expect(() => highs.getBoolOption('output_flag'), throwsStateError);
      expect(
        () => highs.setIntOption('simplex_iteration_limit', 100),
        throwsStateError,
      );
      expect(
        () => highs.getIntOption('simplex_iteration_limit'),
        throwsStateError,
      );
      expect(() => highs.setDoubleOption('time_limit', 10.0), throwsStateError);
      expect(() => highs.getDoubleOption('time_limit'), throwsStateError);
      expect(() => highs.setStringOption('presolve', 'off'), throwsStateError);
      expect(() => highs.getStringOption('presolve'), throwsStateError);
      expect(() => highs.resetOptions(), throwsStateError);
      expect(() => highs.options.outputFlag, throwsStateError);
      expect(() => highs.options.outputFlag = false, throwsStateError);
      expect(() => highs.options.simplexIterationLimit, throwsStateError);
      expect(() => highs.options.timeLimit, throwsStateError);
      expect(() => highs.options.presolve, throwsStateError);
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
      expect(() => highs.run(), throwsStateError);
      expect(() => highs.modelStatus, throwsStateError);
      expect(() => highs.objectiveValue, throwsStateError);
      expect(() => highs.solution, throwsStateError);
      expect(
        () => highs.getIntInfo('simplex_iteration_count'),
        throwsStateError,
      );
      expect(() => highs.getDoubleInfo('mip_gap'), throwsStateError);
      expect(() => highs.getInt64Info('mip_node_count'), throwsStateError);
      expect(() => highs.info.simplexIterationCount, throwsStateError);
      expect(() => highs.info.mipGap, throwsStateError);
      expect(() => highs.info.mipNodeCount, throwsStateError);
    });

    group('options', () {
      test('round-trips bool, int, double, and string options', () {
        final highs = Highs();
        try {
          // Bool option.
          expect(highs.getBoolOption('output_flag'), isTrue);
          highs.setBoolOption('output_flag', false);
          expect(highs.getBoolOption('output_flag'), isFalse);
          highs.setBoolOption('output_flag', true);
          expect(highs.getBoolOption('output_flag'), isTrue);

          // Int option.
          highs.setIntOption('simplex_iteration_limit', 1234);
          expect(highs.getIntOption('simplex_iteration_limit'), equals(1234));

          // Double options.
          highs.setDoubleOption('time_limit', 42.5);
          expect(highs.getDoubleOption('time_limit'), equals(42.5));
          highs.setDoubleOption('mip_rel_gap', 0.05);
          expect(highs.getDoubleOption('mip_rel_gap'), equals(0.05));

          // String option.
          highs.setStringOption('presolve', 'off');
          expect(highs.getStringOption('presolve'), equals('off'));
          highs.setStringOption('presolve', 'on');
          expect(highs.getStringOption('presolve'), equals('on'));
        } finally {
          highs.dispose();
        }
      });

      test('resetOptions restores modified options to defaults', () {
        final highs = Highs();
        try {
          final defaultOutputFlag = highs.getBoolOption('output_flag');
          final defaultIterLimit = highs.getIntOption(
            'simplex_iteration_limit',
          );
          final defaultTimeLimit = highs.getDoubleOption('time_limit');
          final defaultPresolve = highs.getStringOption('presolve');

          highs.setBoolOption('output_flag', !defaultOutputFlag);
          highs.setIntOption('simplex_iteration_limit', 50);
          highs.setDoubleOption('time_limit', 12.5);
          highs.setStringOption('presolve', 'off');

          highs.resetOptions();

          expect(highs.getBoolOption('output_flag'), equals(defaultOutputFlag));
          expect(
            highs.getIntOption('simplex_iteration_limit'),
            equals(defaultIterLimit),
          );
          expect(highs.getDoubleOption('time_limit'), equals(defaultTimeLimit));
          expect(highs.getStringOption('presolve'), equals(defaultPresolve));
        } finally {
          highs.dispose();
        }
      });

      test('unknown option or invalid value throws HighsException', () {
        final highs = Highs();
        try {
          highs.setBoolOption('output_flag', false);

          expect(
            () => highs.setBoolOption('nonexistent_option', true),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.getBoolOption('nonexistent_option'),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.setIntOption('nonexistent_option', 1),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.getIntOption('nonexistent_option'),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.setDoubleOption('nonexistent_option', 1.0),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.getDoubleOption('nonexistent_option'),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.setStringOption('nonexistent_option', 'foo'),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.getStringOption('nonexistent_option'),
            throwsA(isA<HighsException>()),
          );

          // Out-of-range / invalid values.
          expect(
            () => highs.setIntOption('simplex_iteration_limit', -1),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.setDoubleOption('time_limit', -1.0),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.setStringOption('presolve', 'invalid_value'),
            throwsA(isA<HighsException>()),
          );
        } finally {
          highs.dispose();
        }
      });

      test('typed options round-trip bool, int, double, and string', () {
        final highs = Highs();
        try {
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
        } finally {
          highs.dispose();
        }
      });

      test('options.reset restores modified options to defaults', () {
        final highs = Highs();
        try {
          final options = highs.options;
          final defaultOutputFlag = options.outputFlag;
          final defaultIterLimit = options.simplexIterationLimit;
          final defaultTimeLimit = options.timeLimit;
          final defaultPresolve = options.presolve;

          options.outputFlag = !defaultOutputFlag;
          options.simplexIterationLimit = 50;
          options.timeLimit = 12.5;
          options.presolve = 'off';

          options.reset();

          expect(options.outputFlag, equals(defaultOutputFlag));
          expect(options.simplexIterationLimit, equals(defaultIterLimit));
          expect(options.timeLimit, equals(defaultTimeLimit));
          expect(options.presolve, equals(defaultPresolve));
        } finally {
          highs.dispose();
        }
      });

      test('typed options reject invalid values with HighsException', () {
        final highs = Highs();
        try {
          final options = highs.options;
          options.outputFlag = false;

          expect(
            () => options.simplexIterationLimit = -1,
            throwsA(isA<HighsException>()),
          );
          expect(
            () => options.timeLimit = -1.0,
            throwsA(isA<HighsException>()),
          );
          expect(
            () => options.presolve = 'invalid',
            throwsA(isA<HighsException>()),
          );
        } finally {
          highs.dispose();
        }
      });
    });

    group('LP and MIP solving', () {
      test('solves LP minimization with CSC matrix', () {
        final highs = Highs();
        try {
          highs.options.outputFlag = false;
          final inf = highs.infinity;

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
            colUpper: [inf, inf],
            rowLower: [3.0, 4.0],
            rowUpper: [inf, inf],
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

          expect(sol.colDual, hasLength(2));
          expect(sol.colDual[0], closeTo(0.0, 1e-6));
          expect(sol.colDual[1], closeTo(1.0, 1e-6));

          expect(sol.rowDual, hasLength(2));
          expect(sol.rowDual[0], closeTo(1.0, 1e-6));
          expect(sol.rowDual[1], closeTo(0.0, 1e-6));

          expect(
            highs.getIntInfo('simplex_iteration_count'),
            greaterThanOrEqualTo(0),
          );
          expect(
            highs.getIntInfo('primal_solution_status'),
            equals(HighsSolutionStatus.feasible.value),
          );

          final info = highs.info;
          expect(info.simplexIterationCount, greaterThanOrEqualTo(0));
          expect(
            info.primalSolutionStatus,
            equals(HighsSolutionStatus.feasible.value),
          );
          expect(
            info.dualSolutionStatus,
            equals(HighsSolutionStatus.feasible.value),
          );
          expect(info.objectiveFunctionValue, closeTo(3.0, 1e-6));
        } finally {
          highs.dispose();
        }
      });

      test('solves LP maximization with offset and CSR matrix', () {
        final highs = Highs();
        try {
          highs.options.outputFlag = false;
          final inf = highs.infinity;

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
            colUpper: [inf, inf],
            rowLower: [-inf, -inf],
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
        } finally {
          highs.dispose();
        }
      });

      test('detects infeasible LP', () {
        final highs = Highs();
        try {
          highs.options.outputFlag = false;
          final inf = highs.infinity;

          // minimize x0 s.t. x0 >= 5, 0 <= x0 <= 2
          final a = Matrix.fromDense([
            [1.0],
          ]);
          highs.passLp(
            colCost: [1.0],
            colLower: [0.0],
            colUpper: [2.0],
            rowLower: [5.0],
            rowUpper: [inf],
            a: a,
          );

          final status = highs.run();
          expect(status, equals(HighsModelStatus.infeasible));
          expect(highs.modelStatus, equals(HighsModelStatus.infeasible));
        } finally {
          highs.dispose();
        }
      });

      test('detects unbounded LP', () {
        final highs = Highs();
        try {
          highs.options.outputFlag = false;
          final inf = highs.infinity;

          // minimize -x0 s.t. x0 >= 0
          final a = Matrix.zeros(0, 1);
          highs.passLp(
            colCost: [-1.0],
            colLower: [0.0],
            colUpper: [inf],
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
        } finally {
          highs.dispose();
        }
      });

      test('solves pure integer MIP and queries MIP info', () {
        final highs = Highs();
        try {
          highs.options.outputFlag = false;
          final inf = highs.infinity;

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
            colUpper: [inf, inf],
            rowLower: [-inf, -inf],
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

          expect(highs.getInt64Info('mip_node_count'), greaterThanOrEqualTo(0));
          expect(highs.getDoubleInfo('mip_gap'), closeTo(0.0, 1e-6));

          final info = highs.info;
          expect(info.mipNodeCount, greaterThanOrEqualTo(0));
          expect(info.mipGap, closeTo(0.0, 1e-6));
          expect(info.mipDualBound, closeTo(23.0, 1e-6));
        } finally {
          highs.dispose();
        }
      });

      test('solves mixed continuous and integer MIP', () {
        final highs = Highs();
        try {
          highs.options.outputFlag = false;
          final inf = highs.infinity;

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
            rowUpper: [inf],
            a: a,
            integrality: [HighsVarType.integer, HighsVarType.continuous],
          );

          final status = highs.run();
          expect(status, equals(HighsModelStatus.optimal));
          expect(highs.objectiveValue, closeTo(2.5, 1e-6));

          final sol = highs.solution;
          expect(sol.colValue[0], closeTo(2.0, 1e-6));
          expect(sol.colValue[1], closeTo(0.5, 1e-6));
        } finally {
          highs.dispose();
        }
      });

      test('unknown info query throws HighsException', () {
        final highs = Highs();
        try {
          highs.options.outputFlag = false;

          expect(
            () => highs.getIntInfo('nonexistent_info'),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.getDoubleInfo('nonexistent_info'),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.getInt64Info('nonexistent_info'),
            throwsA(isA<HighsException>()),
          );
        } finally {
          highs.dispose();
        }
      });

      test('dimension mismatch in passLp and passMip throws ArgumentError', () {
        final highs = Highs();
        try {
          highs.options.outputFlag = false;
          final a = Matrix.zeros(2, 3);

          expect(
            () => highs.passLp(
              colCost: [1.0, 2.0],
              colLower: [0.0, 0.0, 0.0],
              colUpper: [1.0, 1.0, 1.0],
              rowLower: [0.0, 0.0],
              rowUpper: [1.0, 1.0],
              a: a,
            ),
            throwsArgumentError,
          );
          expect(
            () => highs.passLp(
              colCost: [1.0, 2.0, 3.0],
              colLower: [0.0, 0.0],
              colUpper: [1.0, 1.0, 1.0],
              rowLower: [0.0, 0.0],
              rowUpper: [1.0, 1.0],
              a: a,
            ),
            throwsArgumentError,
          );
          expect(
            () => highs.passLp(
              colCost: [1.0, 2.0, 3.0],
              colLower: [0.0, 0.0, 0.0],
              colUpper: [1.0, 1.0],
              rowLower: [0.0, 0.0],
              rowUpper: [1.0, 1.0],
              a: a,
            ),
            throwsArgumentError,
          );
          expect(
            () => highs.passLp(
              colCost: [1.0, 2.0, 3.0],
              colLower: [0.0, 0.0, 0.0],
              colUpper: [1.0, 1.0, 1.0],
              rowLower: [0.0],
              rowUpper: [1.0, 1.0],
              a: a,
            ),
            throwsArgumentError,
          );
          expect(
            () => highs.passLp(
              colCost: [1.0, 2.0, 3.0],
              colLower: [0.0, 0.0, 0.0],
              colUpper: [1.0, 1.0, 1.0],
              rowLower: [0.0, 0.0],
              rowUpper: [1.0],
              a: a,
            ),
            throwsArgumentError,
          );
          expect(
            () => highs.passMip(
              colCost: [1.0, 2.0, 3.0],
              colLower: [0.0, 0.0, 0.0],
              colUpper: [1.0, 1.0, 1.0],
              rowLower: [0.0, 0.0],
              rowUpper: [1.0, 1.0],
              a: a,
              integrality: [HighsVarType.integer, HighsVarType.continuous],
            ),
            throwsArgumentError,
          );
        } finally {
          highs.dispose();
        }
      });
    });
  });
}
