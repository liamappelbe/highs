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

import 'package:ffi/ffi.dart';
import 'package:highs/highs.dart';
import 'package:test/test.dart';

const double _tol = 1e-6;

Solver _createSolver() {
  final solver = Solver();
  addTearDown(solver.dispose);
  solver.options.outputFlag = false;
  return solver;
}

void _expectVectorCloseTo(
  List<double> actual,
  List<double> expected, {
  double tol = _tol,
}) {
  expect(actual, hasLength(expected.length));
  for (var i = 0; i < expected.length; i++) {
    expect(actual[i], closeTo(expected[i], tol), reason: 'index $i');
  }
}

void _expectIntegral(List<double> values, {double tol = _tol}) {
  for (var i = 0; i < values.length; i++) {
    expect(
      (values[i] - values[i].roundToDouble()).abs(),
      lessThanOrEqualTo(tol),
      reason: 'variable $i = ${values[i]} is not integral',
    );
  }
}

/// Verifies primal feasibility, objective consistency, dual feasibility,
/// strong duality, and complementary slackness for an optimal LP solution.
void _expectLpKktInvariants({
  required List<double> colCost,
  required List<double> colLower,
  required List<double> colUpper,
  required List<double> rowLower,
  required List<double> rowUpper,
  required List<List<double>> denseA,
  required ObjectiveSense sense,
  required double offset,
  required double objectiveValue,
  required Solution sol,
  double tol = 1e-5,
}) {
  final nCol = colCost.length;
  final nRow = rowLower.length;
  final x = sol.colValue;
  final rowVal = sol.rowValue;
  final colDual = sol.colDual!;
  final rowDual = sol.rowDual!;

  // Objective value matches c^T x + offset.
  var cx = 0.0;
  for (var j = 0; j < nCol; j++) {
    cx += colCost[j] * x[j];
  }
  expect(cx + offset, closeTo(objectiveValue, tol));

  // Primal column bounds and row activity A*x.
  for (var j = 0; j < nCol; j++) {
    expect(x[j], greaterThanOrEqualTo(colLower[j] - tol));
    expect(x[j], lessThanOrEqualTo(colUpper[j] + tol));
  }
  for (var i = 0; i < nRow; i++) {
    var ax = 0.0;
    for (var j = 0; j < nCol; j++) {
      ax += denseA[i][j] * x[j];
    }
    expect(rowVal[i], closeTo(ax, tol));
    expect(ax, greaterThanOrEqualTo(rowLower[i] - tol));
    expect(ax, lessThanOrEqualTo(rowUpper[i] + tol));
  }

  // Dual stationarity: A^T y + z = c.
  for (var j = 0; j < nCol; j++) {
    var aty = 0.0;
    for (var i = 0; i < nRow; i++) {
      aty += denseA[i][j] * rowDual[i];
    }
    expect(aty + colDual[j], closeTo(colCost[j], tol));
  }

  // Dual feasibility sign and complementary slackness.
  final sign = sense == ObjectiveSense.minimize ? 1.0 : -1.0;
  for (var i = 0; i < nRow; i++) {
    final atLower = (rowVal[i] - rowLower[i]).abs() <= tol;
    final atUpper = (rowVal[i] - rowUpper[i]).abs() <= tol;
    if (!atLower && !atUpper) {
      expect(rowDual[i], closeTo(0.0, tol));
    } else if (atLower && !atUpper) {
      expect(sign * rowDual[i], greaterThanOrEqualTo(-tol));
    } else if (atUpper && !atLower) {
      expect(sign * rowDual[i], lessThanOrEqualTo(tol));
    }
  }
  for (var j = 0; j < nCol; j++) {
    final atLower = (x[j] - colLower[j]).abs() <= tol;
    final atUpper = (x[j] - colUpper[j]).abs() <= tol;
    if (!atLower && !atUpper) {
      expect(colDual[j], closeTo(0.0, tol));
    } else if (atLower && !atUpper) {
      expect(sign * colDual[j], greaterThanOrEqualTo(-tol));
    } else if (atUpper && !atLower) {
      expect(sign * colDual[j], lessThanOrEqualTo(tol));
    }
  }

  // Strong duality: c^T x = y^T (A x) + z^T x.
  var dualObj = 0.0;
  for (var i = 0; i < nRow; i++) {
    dualObj += rowDual[i] * rowVal[i];
  }
  for (var j = 0; j < nCol; j++) {
    dualObj += colDual[j] * x[j];
  }
  expect(dualObj, closeTo(cx, tol));
}

/// Verifies primal feasibility, quadratic objective consistency, dual sign
/// feasibility, complementary slackness, and QP KKT stationarity
/// (`Q * x + c - A^T * y - z == 0`) for an optimal QP solution.
void _expectQpKktInvariants({
  required List<double> colCost,
  required List<double> colLower,
  required List<double> colUpper,
  required List<double> rowLower,
  required List<double> rowUpper,
  required List<List<double>> denseA,
  required List<List<double>> denseQ,
  required ObjectiveSense sense,
  required double offset,
  required double objectiveValue,
  required Solution sol,
  double tol = 1e-5,
}) {
  final nCol = colCost.length;
  final nRow = rowLower.length;
  final x = sol.colValue;
  final rowVal = sol.rowValue;
  final colDual = sol.colDual!;
  final rowDual = sol.rowDual!;

  // Compute Q * x and verify 0.5 * x^T * Q * x + c^T * x + offset == obj.
  final qx = List<double>.filled(nCol, 0.0);
  var xtqx = 0.0;
  var cx = 0.0;
  for (var i = 0; i < nCol; i++) {
    var sum = 0.0;
    for (var j = 0; j < nCol; j++) {
      sum += denseQ[i][j] * x[j];
    }
    qx[i] = sum;
    xtqx += x[i] * sum;
    cx += colCost[i] * x[i];
  }
  expect(0.5 * xtqx + cx + offset, closeTo(objectiveValue, tol));

  // Primal column bounds and row activity A * x.
  for (var j = 0; j < nCol; j++) {
    expect(x[j], greaterThanOrEqualTo(colLower[j] - tol));
    expect(x[j], lessThanOrEqualTo(colUpper[j] + tol));
  }
  for (var i = 0; i < nRow; i++) {
    var ax = 0.0;
    for (var j = 0; j < nCol; j++) {
      ax += denseA[i][j] * x[j];
    }
    expect(rowVal[i], closeTo(ax, tol));
    expect(ax, greaterThanOrEqualTo(rowLower[i] - tol));
    expect(ax, lessThanOrEqualTo(rowUpper[i] + tol));
  }

  // QP stationarity: Q * x + c - A^T * y - z == 0.
  for (var j = 0; j < nCol; j++) {
    var aty = 0.0;
    for (var i = 0; i < nRow; i++) {
      aty += denseA[i][j] * rowDual[i];
    }
    expect(qx[j] + colCost[j] - aty - colDual[j], closeTo(0.0, tol));
  }

  // Dual sign feasibility and complementary slackness.
  final sign = sense == ObjectiveSense.minimize ? 1.0 : -1.0;
  for (var i = 0; i < nRow; i++) {
    final atLower = (rowVal[i] - rowLower[i]).abs() <= tol;
    final atUpper = (rowVal[i] - rowUpper[i]).abs() <= tol;
    if (!atLower && !atUpper) {
      expect(rowDual[i], closeTo(0.0, tol));
    } else if (atLower && !atUpper) {
      expect(sign * rowDual[i], greaterThanOrEqualTo(-tol));
    } else if (atUpper && !atLower) {
      expect(sign * rowDual[i], lessThanOrEqualTo(tol));
    }
  }
  for (var j = 0; j < nCol; j++) {
    final atLower = (x[j] - colLower[j]).abs() <= tol;
    final atUpper = (x[j] - colUpper[j]).abs() <= tol;
    if (!atLower && !atUpper) {
      expect(colDual[j], closeTo(0.0, tol));
    } else if (atLower && !atUpper) {
      expect(sign * colDual[j], greaterThanOrEqualTo(-tol));
    } else if (atUpper && !atLower) {
      expect(sign * colDual[j], lessThanOrEqualTo(tol));
    }
  }
}

/// Canonical model from upstream `call_highs_from_c.c` / `call_highs_from_cpp.cpp`.
const _canonicalDenseA = [
  [0.0, 1.0],
  [1.0, 2.0],
  [3.0, 2.0],
];
const _canonicalColCost = [1.0, 1.0];
const _canonicalColLower = [0.0, 1.0];
const _canonicalColUpper = [4.0, double.infinity];
const _canonicalRowLower = [-double.infinity, 5.0, 6.0];
const _canonicalRowUpper = [7.0, 15.0, double.infinity];
const _canonicalOffset = 3.0;

void _passCanonicalModel(
  Solver highs, {
  ObjectiveSense sense = ObjectiveSense.minimize,
  MatrixFormat format = MatrixFormat.colwise,
  List<VariableType>? integrality,
}) {
  final a = Matrix.fromDense(_canonicalDenseA, format: format);
  if (integrality == null) {
    highs.passLp(
      colCost: _canonicalColCost,
      colLower: _canonicalColLower,
      colUpper: _canonicalColUpper,
      rowLower: _canonicalRowLower,
      rowUpper: _canonicalRowUpper,
      a: a,
      sense: sense,
      offset: _canonicalOffset,
    );
  } else {
    highs.passMip(
      colCost: _canonicalColCost,
      colLower: _canonicalColLower,
      colUpper: _canonicalColUpper,
      rowLower: _canonicalRowLower,
      rowUpper: _canonicalRowUpper,
      a: a,
      integrality: integrality,
      sense: sense,
      offset: _canonicalOffset,
    );
  }
}

void main() {
  group('Upstream HiGHS examples', () {
    group('call_highs_from_c / call_highs_from_cpp canonical model', () {
      test('LP minimize', () {
        final highs = _createSolver();
        _passCanonicalModel(highs, sense: ObjectiveSense.minimize);

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(5.75, _tol));

        final sol = highs.solution;
        _expectVectorCloseTo(sol.colValue, [0.5, 2.25]);
        _expectVectorCloseTo(sol.rowValue, [2.25, 5.0, 6.0]);
        _expectVectorCloseTo(sol.colDual!, [0.0, 0.0]);
        _expectVectorCloseTo(sol.rowDual!, [0.0, 0.25, 0.25]);
        expect(
          highs.info.primalSolutionStatus,
          equals(SolutionStatus.feasible),
        );
        expect(highs.info.dualSolutionStatus, equals(SolutionStatus.feasible));
      });

      test('LP maximize', () {
        final highs = _createSolver();
        _passCanonicalModel(highs, sense: ObjectiveSense.maximize);

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(12.5, _tol));

        final sol = highs.solution;
        _expectVectorCloseTo(sol.colValue, [4.0, 5.5]);
        _expectVectorCloseTo(sol.rowValue, [5.5, 15.0, 23.0]);
        _expectVectorCloseTo(sol.colDual!, [0.5, 0.0]);
        _expectVectorCloseTo(sol.rowDual!, [0.0, 0.5, 0.0]);
      });

      test('MIP maximize', () {
        final highs = _createSolver();
        _passCanonicalModel(
          highs,
          sense: ObjectiveSense.maximize,
          integrality: [VariableType.integer, VariableType.integer],
        );

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(12.0, _tol));

        final sol = highs.solution;
        _expectIntegral(sol.colValue);
        expect(
          sol.colValue[0] + sol.colValue[1] + _canonicalOffset,
          closeTo(12.0, _tol),
        );
        expect(sol.colDual, isNull);
        expect(sol.rowDual, isNull);
        expect(highs.info.dualSolutionStatus, equals(SolutionStatus.none));
      });

      test('MIP minimize', () {
        final highs = _createSolver();
        _passCanonicalModel(
          highs,
          sense: ObjectiveSense.minimize,
          integrality: [VariableType.integer, VariableType.integer],
        );

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(6.0, _tol));

        final sol = highs.solution;
        _expectIntegral(sol.colValue);
        expect(
          sol.colValue[0] + sol.colValue[1] + _canonicalOffset,
          closeTo(6.0, _tol),
        );
        expect(sol.colDual, isNull);
        expect(sol.rowDual, isNull);
      });
    });

    test('call_highs_from_python blending LP', () {
      final highs = _createSolver();
      final a = Matrix.fromDense([
        [0.3, 0.5],
        [0.7, 0.5],
      ]);

      highs.passLp(
        colCost: [8.0, 10.0],
        colLower: [0.0, 0.0],
        colUpper: [double.infinity, double.infinity],
        rowLower: [-double.infinity, -double.infinity],
        rowUpper: [120.0, 210.0],
        a: a,
        sense: ObjectiveSense.maximize,
      );

      expect(highs.run(), equals(ModelStatus.optimal));
      expect(highs.objectiveValue, closeTo(2850.0, _tol));

      final sol = highs.solution;
      _expectVectorCloseTo(sol.colValue, [225.0, 105.0]);
      _expectVectorCloseTo(sol.rowValue, [120.0, 210.0]);
      _expectVectorCloseTo(sol.colDual!, [0.0, 0.0]);
      _expectVectorCloseTo(sol.rowDual!, [15.0, 5.0]);
    });

    test('chip0 / chip furniture LP', () {
      final highs = _createSolver();
      final a = Matrix.fromDense([
        [1.0, 2.0],
        [1.0, 4.0],
      ]);

      highs.passLp(
        colCost: [10.0, 25.0],
        colLower: [0.0, 0.0],
        colUpper: [double.infinity, double.infinity],
        rowLower: [-double.infinity, -double.infinity],
        rowUpper: [80.0, 120.0],
        a: a,
        sense: ObjectiveSense.maximize,
      );

      expect(highs.run(), equals(ModelStatus.optimal));
      expect(highs.objectiveValue, closeTo(900.0, _tol));

      final sol = highs.solution;
      _expectVectorCloseTo(sol.colValue, [40.0, 20.0]);
      _expectVectorCloseTo(sol.rowValue, [80.0, 120.0]);
      _expectVectorCloseTo(sol.colDual!, [0.0, 0.0]);
      _expectVectorCloseTo(sol.rowDual!, [7.5, 2.5]);
    });

    group('distillation LP and MIP', () {
      const denseA = [
        [2.0, 2.0],
        [3.0, 4.0],
        [2.0, 1.0],
      ];
      const colCost = [8.0, 10.0];
      const colLower = [0.0, 0.0];
      const colUpper = [double.infinity, double.infinity];
      const rowLower = [7.0, 12.0, 6.0];
      const rowUpper = [double.infinity, double.infinity, double.infinity];

      test('LP relaxation', () {
        final highs = _createSolver();
        highs.passLp(
          colCost: colCost,
          colLower: colLower,
          colUpper: colUpper,
          rowLower: rowLower,
          rowUpper: rowUpper,
          a: Matrix.fromDense(denseA),
        );

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(31.2, _tol));

        final sol = highs.solution;
        _expectVectorCloseTo(sol.colValue, [2.4, 1.2]);
        _expectVectorCloseTo(sol.rowValue, [7.2, 12.0, 6.0]);
        _expectVectorCloseTo(sol.colDual!, [0.0, 0.0]);
        _expectVectorCloseTo(sol.rowDual!, [0.0, 2.4, 0.4]);
      });

      test('integer MIP', () {
        final highs = _createSolver();
        highs.passMip(
          colCost: colCost,
          colLower: colLower,
          colUpper: colUpper,
          rowLower: rowLower,
          rowUpper: rowUpper,
          a: Matrix.fromDense(denseA),
          integrality: [VariableType.integer, VariableType.integer],
        );

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(32.0, _tol));

        final sol = highs.solution;
        _expectVectorCloseTo(sol.colValue, [4.0, 0.0]);
        _expectVectorCloseTo(sol.rowValue, [8.0, 12.0, 8.0]);
        expect(sol.colDual, isNull);
        expect(sol.rowDual, isNull);
      });
    });

    test('minimal free-variable LP', () {
      final highs = _createSolver();
      final a = Matrix.fromDense([
        [-1.0, 1.0],
        [1.0, 1.0],
      ]);

      highs.passLp(
        colCost: [0.0, 1.0],
        colLower: [-double.infinity, -double.infinity],
        colUpper: [double.infinity, double.infinity],
        rowLower: [2.0, 0.0],
        rowUpper: [double.infinity, double.infinity],
        a: a,
      );

      expect(highs.run(), equals(ModelStatus.optimal));
      expect(highs.objectiveValue, closeTo(1.0, _tol));

      final sol = highs.solution;
      _expectVectorCloseTo(sol.colValue, [-1.0, 1.0]);
      _expectVectorCloseTo(sol.rowValue, [2.0, 0.0]);
      _expectVectorCloseTo(sol.colDual!, [0.0, 0.0]);
      _expectVectorCloseTo(sol.rowDual!, [0.5, 0.5]);
    });

    test('knapsack 0-1 MIP', () {
      final highs = _createSolver();
      final a = Matrix.fromDense([
        [4.0, 3.0, 1.0, 5.0, 4.0],
      ]);

      highs.passMip(
        colCost: [8.0, 5.0, 3.0, 11.0, 7.0],
        colLower: List.filled(5, 0.0),
        colUpper: List.filled(5, 1.0),
        rowLower: [-double.infinity],
        rowUpper: [11.0],
        a: a,
        integrality: List.filled(5, VariableType.integer),
        sense: ObjectiveSense.maximize,
      );

      expect(highs.run(), equals(ModelStatus.optimal));
      expect(highs.objectiveValue, closeTo(22.0, _tol));

      final sol = highs.solution;
      _expectVectorCloseTo(sol.colValue, [1.0, 0.0, 1.0, 1.0, 0.0]);
      _expectVectorCloseTo(sol.rowValue, [10.0]);
      expect(sol.colDual, isNull);
      expect(sol.rowDual, isNull);
    });

    test('network_flow shortest-path binary MIP', () {
      final highs = _createSolver();
      // Directed edges: 0: A->B (2.0), 1: B->D (3.0), 2: A->C (1.5),
      // 3: B->C (2.5), 4: C->D (1.0).
      // Rows (out - in): A = 1, B = 0, C = 0, D = -1.
      final a = Matrix.fromDense([
        [1.0, 0.0, 1.0, 0.0, 0.0],
        [-1.0, 1.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, -1.0, -1.0, 1.0],
        [0.0, -1.0, 0.0, 0.0, -1.0],
      ]);

      highs.passMip(
        colCost: [2.0, 3.0, 1.5, 2.5, 1.0],
        colLower: List.filled(5, 0.0),
        colUpper: List.filled(5, 1.0),
        rowLower: [1.0, 0.0, 0.0, -1.0],
        rowUpper: [1.0, 0.0, 0.0, -1.0],
        a: a,
        integrality: List.filled(5, VariableType.integer),
      );

      expect(highs.run(), equals(ModelStatus.optimal));
      expect(highs.objectiveValue, closeTo(2.5, _tol));

      final sol = highs.solution;
      _expectVectorCloseTo(sol.colValue, [0.0, 0.0, 1.0, 0.0, 1.0]);
      _expectVectorCloseTo(sol.rowValue, [1.0, 0.0, 0.0, -1.0]);
      expect(sol.colDual, isNull);
      expect(sol.rowDual, isNull);
    });

    test('nqueens 8-queens 64-variable binary MIP', () {
      const n = 8;
      final nVars = n * n;
      final triplets = <(int, int, double)>[];
      final rowLower = <double>[];
      final rowUpper = <double>[];
      var row = 0;

      // 8 row constraints: sum_c x[r, c] == 1.
      for (var r = 0; r < n; r++) {
        for (var c = 0; c < n; c++) {
          triplets.add((row, r * n + c, 1.0));
        }
        rowLower.add(1.0);
        rowUpper.add(1.0);
        row++;
      }

      // 8 column constraints: sum_r x[r, c] == 1.
      for (var c = 0; c < n; c++) {
        for (var r = 0; r < n; r++) {
          triplets.add((row, r * n + c, 1.0));
        }
        rowLower.add(1.0);
        rowUpper.add(1.0);
        row++;
      }

      // 15 main diagonal constraints (r - c == d, d in -(n-1)..(n-1)): <= 1.
      for (var d = -(n - 1); d <= n - 1; d++) {
        for (var r = 0; r < n; r++) {
          final c = r - d;
          if (c >= 0 && c < n) {
            triplets.add((row, r * n + c, 1.0));
          }
        }
        rowLower.add(-double.infinity);
        rowUpper.add(1.0);
        row++;
      }

      // 15 anti-diagonal constraints (r + c == s, s in 0..2*(n-1)): <= 1.
      for (var s = 0; s <= 2 * (n - 1); s++) {
        for (var r = 0; r < n; r++) {
          final c = s - r;
          if (c >= 0 && c < n) {
            triplets.add((row, r * n + c, 1.0));
          }
        }
        rowLower.add(-double.infinity);
        rowUpper.add(1.0);
        row++;
      }

      expect(row, equals(46));
      final a = Matrix.fromTriplets(row, nVars, triplets);

      final highs = _createSolver();
      highs.passMip(
        colCost: List.filled(nVars, 0.0),
        colLower: List.filled(nVars, 0.0),
        colUpper: List.filled(nVars, 1.0),
        rowLower: rowLower,
        rowUpper: rowUpper,
        a: a,
        integrality: List.filled(nVars, VariableType.integer),
      );

      expect(highs.run(), equals(ModelStatus.optimal));
      final sol = highs.solution;
      expect(sol.colValue, hasLength(nVars));
      expect(sol.colDual, isNull);
      expect(sol.rowDual, isNull);

      final board = List.generate(n, (_) => List.filled(n, 0));
      var totalQueens = 0;
      for (var r = 0; r < n; r++) {
        for (var c = 0; c < n; c++) {
          final v = sol.colValue[r * n + c];
          expect(v, anyOf(closeTo(0.0, _tol), closeTo(1.0, _tol)));
          final bit = v.round();
          board[r][c] = bit;
          totalQueens += bit;
        }
      }
      expect(totalQueens, equals(n));

      for (var r = 0; r < n; r++) {
        expect(board[r].reduce((a, b) => a + b), equals(1));
      }
      for (var c = 0; c < n; c++) {
        var colSum = 0;
        for (var r = 0; r < n; r++) {
          colSum += board[r][c];
        }
        expect(colSum, equals(1));
      }
      for (var d = -(n - 1); d <= n - 1; d++) {
        var diagSum = 0;
        for (var r = 0; r < n; r++) {
          final c = r - d;
          if (c >= 0 && c < n) diagSum += board[r][c];
        }
        expect(diagSum, lessThanOrEqualTo(1));
      }
      for (var s = 0; s <= 2 * (n - 1); s++) {
        var antiDiagSum = 0;
        for (var r = 0; r < n; r++) {
          final c = s - r;
          if (c >= 0 && c < n) antiDiagSum += board[r][c];
        }
        expect(antiDiagSum, lessThanOrEqualTo(1));
      }
    });
  });

  group('Parity, solver properties, and invariants', () {
    test('raw Highs_lpCall matches Solver.passLp', () {
      final highs = _createSolver();
      final a = Matrix.fromDense(_canonicalDenseA);
      _passCanonicalModel(highs, sense: ObjectiveSense.minimize);
      final wrapperStatus = highs.run();
      final wrapperObj = highs.objectiveValue;
      final wrapperSol = highs.solution;

      using((arena) {
        final colCostPtr = arena<ffi.Double>(2)
          ..asTypedList(2).setAll(0, _canonicalColCost);
        final colLowerPtr = arena<ffi.Double>(2)
          ..asTypedList(2).setAll(0, _canonicalColLower);
        final colUpperPtr = arena<ffi.Double>(2)
          ..asTypedList(2).setAll(0, _canonicalColUpper);
        final rowLowerPtr = arena<ffi.Double>(3)
          ..asTypedList(3).setAll(0, _canonicalRowLower);
        final rowUpperPtr = arena<ffi.Double>(3)
          ..asTypedList(3).setAll(0, _canonicalRowUpper);
        final aStartPtr = arena<HighsInt>(a.start.length);
        for (var i = 0; i < a.start.length; i++) {
          aStartPtr[i] = a.start[i];
        }
        final aIndexPtr = arena<HighsInt>(a.index.length);
        for (var i = 0; i < a.index.length; i++) {
          aIndexPtr[i] = a.index[i];
        }
        final aValuePtr = arena<ffi.Double>(a.value.length)
          ..asTypedList(a.value.length).setAll(0, a.value);

        final colValuePtr = arena<ffi.Double>(2);
        final colDualPtr = arena<ffi.Double>(2);
        final rowValuePtr = arena<ffi.Double>(3);
        final rowDualPtr = arena<ffi.Double>(3);
        final colBasisPtr = arena<HighsInt>(2);
        final rowBasisPtr = arena<HighsInt>(3);
        final modelStatusPtr = arena<HighsInt>();

        final runStatus = Highs_lpCall(
          2,
          3,
          a.nnz,
          kHighsMatrixFormatColwise,
          kHighsObjSenseMinimize,
          _canonicalOffset,
          colCostPtr,
          colLowerPtr,
          colUpperPtr,
          rowLowerPtr,
          rowUpperPtr,
          aStartPtr,
          aIndexPtr,
          aValuePtr,
          colValuePtr,
          colDualPtr,
          rowValuePtr,
          rowDualPtr,
          colBasisPtr,
          rowBasisPtr,
          modelStatusPtr,
        );
        expect(runStatus, equals(kHighsStatusOk));
        expect(
          ModelStatus.fromValue(modelStatusPtr.value),
          equals(wrapperStatus),
        );

        final rawColValue = colValuePtr.asTypedList(2);
        final rawObj =
            _canonicalOffset +
            _canonicalColCost[0] * rawColValue[0] +
            _canonicalColCost[1] * rawColValue[1];
        expect(rawObj, closeTo(wrapperObj, _tol));
        _expectVectorCloseTo(rawColValue, wrapperSol.colValue);
        _expectVectorCloseTo(rowValuePtr.asTypedList(3), wrapperSol.rowValue);
        _expectVectorCloseTo(colDualPtr.asTypedList(2), wrapperSol.colDual!);
        _expectVectorCloseTo(rowDualPtr.asTypedList(3), wrapperSol.rowDual!);
      });
    });

    test('raw Highs_mipCall matches Solver.passMip', () {
      const colCost = [8.0, 5.0, 3.0, 11.0, 7.0];
      const colLower = [0.0, 0.0, 0.0, 0.0, 0.0];
      const colUpper = [1.0, 1.0, 1.0, 1.0, 1.0];
      const rowLower = [-double.infinity];
      const rowUpper = [11.0];
      final a = Matrix.fromDense([
        [4.0, 3.0, 1.0, 5.0, 4.0],
      ]);

      final highs = _createSolver();
      highs.passMip(
        colCost: colCost,
        colLower: colLower,
        colUpper: colUpper,
        rowLower: rowLower,
        rowUpper: rowUpper,
        a: a,
        integrality: List.filled(5, VariableType.integer),
        sense: ObjectiveSense.maximize,
      );
      final wrapperStatus = highs.run();
      final wrapperObj = highs.objectiveValue;
      final wrapperSol = highs.solution;

      using((arena) {
        final colCostPtr = arena<ffi.Double>(5)
          ..asTypedList(5).setAll(0, colCost);
        final colLowerPtr = arena<ffi.Double>(5)
          ..asTypedList(5).setAll(0, colLower);
        final colUpperPtr = arena<ffi.Double>(5)
          ..asTypedList(5).setAll(0, colUpper);
        final rowLowerPtr = arena<ffi.Double>(1)
          ..asTypedList(1).setAll(0, rowLower);
        final rowUpperPtr = arena<ffi.Double>(1)
          ..asTypedList(1).setAll(0, rowUpper);
        final aStartPtr = arena<HighsInt>(a.start.length);
        for (var i = 0; i < a.start.length; i++) {
          aStartPtr[i] = a.start[i];
        }
        final aIndexPtr = arena<HighsInt>(a.index.length);
        for (var i = 0; i < a.index.length; i++) {
          aIndexPtr[i] = a.index[i];
        }
        final aValuePtr = arena<ffi.Double>(a.value.length)
          ..asTypedList(a.value.length).setAll(0, a.value);
        final integralityPtr = arena<HighsInt>(5);
        for (var i = 0; i < 5; i++) {
          integralityPtr[i] = kHighsVarTypeInteger;
        }
        final colValuePtr = arena<ffi.Double>(5);
        final rowValuePtr = arena<ffi.Double>(1);
        final modelStatusPtr = arena<HighsInt>();

        final runStatus = Highs_mipCall(
          5,
          1,
          a.nnz,
          kHighsMatrixFormatColwise,
          kHighsObjSenseMaximize,
          0.0,
          colCostPtr,
          colLowerPtr,
          colUpperPtr,
          rowLowerPtr,
          rowUpperPtr,
          aStartPtr,
          aIndexPtr,
          aValuePtr,
          integralityPtr,
          colValuePtr,
          rowValuePtr,
          modelStatusPtr,
        );
        expect(runStatus, equals(kHighsStatusOk));
        expect(
          ModelStatus.fromValue(modelStatusPtr.value),
          equals(wrapperStatus),
        );

        final rawColValue = colValuePtr.asTypedList(5);
        var rawObj = 0.0;
        for (var i = 0; i < 5; i++) {
          rawObj += colCost[i] * rawColValue[i];
        }
        expect(rawObj, closeTo(wrapperObj, _tol));
        _expectVectorCloseTo(rawColValue, wrapperSol.colValue);
        _expectVectorCloseTo(rowValuePtr.asTypedList(1), wrapperSol.rowValue);
      });
    });

    test('CSC and CSR (including unsorted minor indices) produce equivalent '
        'LP and MIP solutions', () {
      // Unsorted CSC and CSR encodings of _canonicalDenseA:
      // [[0, 1], [1, 2], [3, 2]]
      final unsortedCsc = Matrix.fromCsc(
        rows: 3,
        cols: 2,
        colPointers: [0, 2, 5],
        rowIndices: [2, 1, 2, 0, 1],
        values: [3.0, 1.0, 2.0, 1.0, 2.0],
      );
      final unsortedCsr = Matrix.fromCsr(
        rows: 3,
        cols: 2,
        rowPointers: [0, 1, 3, 5],
        colIndices: [1, 1, 0, 1, 0],
        values: [1.0, 2.0, 1.0, 2.0, 3.0],
      );
      final sortedCsc = Matrix.fromDense(
        _canonicalDenseA,
        format: MatrixFormat.colwise,
      );
      final sortedCsr = Matrix.fromDense(
        _canonicalDenseA,
        format: MatrixFormat.rowwise,
      );

      // LP equivalence.
      final lpMatrices = [sortedCsc, sortedCsr, unsortedCsc, unsortedCsr];
      Solution? baselineLp;
      double? baselineLpObj;
      for (final m in lpMatrices) {
        final highs = _createSolver();
        highs.passLp(
          colCost: _canonicalColCost,
          colLower: _canonicalColLower,
          colUpper: _canonicalColUpper,
          rowLower: _canonicalRowLower,
          rowUpper: _canonicalRowUpper,
          a: m,
          offset: _canonicalOffset,
        );
        expect(highs.run(), equals(ModelStatus.optimal));
        final sol = highs.solution;
        if (baselineLp == null) {
          baselineLp = sol;
          baselineLpObj = highs.objectiveValue;
        } else {
          expect(highs.objectiveValue, closeTo(baselineLpObj!, _tol));
          _expectVectorCloseTo(sol.colValue, baselineLp.colValue);
          _expectVectorCloseTo(sol.rowValue, baselineLp.rowValue);
          _expectVectorCloseTo(sol.colDual!, baselineLp.colDual!);
          _expectVectorCloseTo(sol.rowDual!, baselineLp.rowDual!);
        }
      }

      // MIP equivalence.
      const distDenseA = [
        [2.0, 2.0],
        [3.0, 4.0],
        [2.0, 1.0],
      ];
      final mipMatrices = [
        Matrix.fromDense(distDenseA, format: MatrixFormat.colwise),
        Matrix.fromDense(distDenseA, format: MatrixFormat.rowwise),
        Matrix.fromCsc(
          rows: 3,
          cols: 2,
          colPointers: [0, 3, 6],
          rowIndices: [2, 0, 1, 1, 2, 0],
          values: [2.0, 2.0, 3.0, 4.0, 1.0, 2.0],
        ),
        Matrix.fromCsr(
          rows: 3,
          cols: 2,
          rowPointers: [0, 2, 4, 6],
          colIndices: [1, 0, 1, 0, 1, 0],
          values: [2.0, 2.0, 4.0, 3.0, 1.0, 2.0],
        ),
      ];
      for (final m in mipMatrices) {
        final highs = _createSolver();
        highs.passMip(
          colCost: [8.0, 10.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [7.0, 12.0, 6.0],
          rowUpper: [double.infinity, double.infinity, double.infinity],
          a: m,
          integrality: [VariableType.integer, VariableType.integer],
        );
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(32.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [4.0, 0.0]);
      }
    });

    test('LP strong duality and complementary slackness invariants', () {
      final cases = [
        (
          name: 'canonical min',
          colCost: _canonicalColCost,
          colLower: _canonicalColLower,
          colUpper: _canonicalColUpper,
          rowLower: _canonicalRowLower,
          rowUpper: _canonicalRowUpper,
          denseA: _canonicalDenseA,
          sense: ObjectiveSense.minimize,
          offset: _canonicalOffset,
        ),
        (
          name: 'canonical max',
          colCost: _canonicalColCost,
          colLower: _canonicalColLower,
          colUpper: _canonicalColUpper,
          rowLower: _canonicalRowLower,
          rowUpper: _canonicalRowUpper,
          denseA: _canonicalDenseA,
          sense: ObjectiveSense.maximize,
          offset: _canonicalOffset,
        ),
        (
          name: 'distillation min',
          colCost: [8.0, 10.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [7.0, 12.0, 6.0],
          rowUpper: [double.infinity, double.infinity, double.infinity],
          denseA: [
            [2.0, 2.0],
            [3.0, 4.0],
            [2.0, 1.0],
          ],
          sense: ObjectiveSense.minimize,
          offset: 0.0,
        ),
        (
          name: 'blending max',
          colCost: [8.0, 10.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [-double.infinity, -double.infinity],
          rowUpper: [120.0, 210.0],
          denseA: [
            [0.3, 0.5],
            [0.7, 0.5],
          ],
          sense: ObjectiveSense.maximize,
          offset: 0.0,
        ),
        (
          name: 'minimal free-variable min',
          colCost: [0.0, 1.0],
          colLower: [-double.infinity, -double.infinity],
          colUpper: [double.infinity, double.infinity],
          rowLower: [2.0, 0.0],
          rowUpper: [double.infinity, double.infinity],
          denseA: [
            [-1.0, 1.0],
            [1.0, 1.0],
          ],
          sense: ObjectiveSense.minimize,
          offset: 0.0,
        ),
      ];

      for (final c in cases) {
        final highs = _createSolver();
        highs.passLp(
          colCost: c.colCost,
          colLower: c.colLower,
          colUpper: c.colUpper,
          rowLower: c.rowLower,
          rowUpper: c.rowUpper,
          a: Matrix.fromDense(c.denseA),
          sense: c.sense,
          offset: c.offset,
        );
        expect(highs.run(), equals(ModelStatus.optimal), reason: c.name);
        _expectLpKktInvariants(
          colCost: c.colCost,
          colLower: c.colLower,
          colUpper: c.colUpper,
          rowLower: c.rowLower,
          rowUpper: c.rowUpper,
          denseA: c.denseA,
          sense: c.sense,
          offset: c.offset,
          objectiveValue: highs.objectiveValue,
          sol: highs.solution,
        );
      }
    });

    test('alternative LP solvers (simplex vs ipm) agree', () {
      final simplexHighs = _createSolver();
      simplexHighs.options.solver = 'simplex';
      _passCanonicalModel(simplexHighs, sense: ObjectiveSense.minimize);
      expect(simplexHighs.run(), equals(ModelStatus.optimal));

      final ipmHighs = _createSolver();
      ipmHighs.options.solver = 'ipm';
      _passCanonicalModel(ipmHighs, sense: ObjectiveSense.minimize);
      expect(ipmHighs.run(), equals(ModelStatus.optimal));

      expect(
        ipmHighs.objectiveValue,
        closeTo(simplexHighs.objectiveValue, 1e-5),
      );
      _expectVectorCloseTo(
        ipmHighs.solution.colValue,
        simplexHighs.solution.colValue,
        tol: 1e-5,
      );
      _expectVectorCloseTo(
        ipmHighs.solution.rowValue,
        simplexHighs.solution.rowValue,
        tol: 1e-5,
      );
    });

    group('special MIP variable types', () {
      test('semiContinuous variable takes 0 or [lower, upper]', () {
        // Minimize x0 + 3*x1 s.t. x0 + x1 >= 2.5
        // x0 is semi-continuous in {0} U [5, 10], x1 is continuous in [0, 10].
        // Setting x0 = 5 gives cost 5.0; setting x0 = 0, x1 = 2.5 gives 7.5.
        final highs = _createSolver();
        highs.passMip(
          colCost: [1.0, 3.0],
          colLower: [5.0, 0.0],
          colUpper: [10.0, 10.0],
          rowLower: [2.5],
          rowUpper: [double.infinity],
          a: Matrix.fromDense([
            [1.0, 1.0],
          ]),
          integrality: [VariableType.semiContinuous, VariableType.continuous],
        );

        // HiGHS default mip_feasibility_tolerance is 1e-6, so a semi-continuous
        // bound can land at 5.0 - 1e-6 (4.999999).
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(5.0, 1e-5));
        _expectVectorCloseTo(highs.solution.colValue, [5.0, 0.0], tol: 1e-5);

        // Now make x0 more expensive so optimal chooses x0 = 0, x1 = 2.5 (cost 5.0).
        highs.clearModel();
        highs.passMip(
          colCost: [2.0, 2.0],
          colLower: [5.0, 0.0],
          colUpper: [10.0, 10.0],
          rowLower: [2.5],
          rowUpper: [double.infinity],
          a: Matrix.fromDense([
            [1.0, 1.0],
          ]),
          integrality: [VariableType.semiContinuous, VariableType.continuous],
        );
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(5.0, 1e-5));
        _expectVectorCloseTo(highs.solution.colValue, [0.0, 2.5], tol: 1e-5);
      });

      test('semiInteger variable takes 0 or integer in [lower, upper]', () {
        // Minimize 1.5*x0 + 10*x1 s.t. x0 + x1 >= 3.2
        // x0 is semi-integer in {0} U ([3, 10] cap Z), x1 continuous in [0, 10].
        // Optimal: x0 = 4, x1 = 0 -> obj = 6.0 (vs x0 = 3, x1 = 0.2 -> 6.5).
        final highs = _createSolver();
        highs.passMip(
          colCost: [1.5, 10.0],
          colLower: [3.0, 0.0],
          colUpper: [10.0, 10.0],
          rowLower: [3.2],
          rowUpper: [double.infinity],
          a: Matrix.fromDense([
            [1.0, 1.0],
          ]),
          integrality: [VariableType.semiInteger, VariableType.continuous],
        );

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(6.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [4.0, 0.0]);
      });
    });

    group('re-solving, model replacement, and warning limits', () {
      test('clearSolver, clearModel, and clear lifecycle', () {
        final highs = _createSolver();
        highs.options.presolve = 'off';

        // Solve LP.
        _passCanonicalModel(highs, sense: ObjectiveSense.minimize);
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(5.75, _tol));

        // clearSolver keeps model and options, clears solution, allows re-solve.
        highs.clearSolver();
        expect(highs.numCol, equals(2));
        expect(highs.numRow, equals(3));
        expect(highs.options.presolve, equals('off'));
        expect(() => highs.solution, throwsA(isA<HighsException>()));
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(5.75, _tol));

        // clearModel drops model, preserves options, allows loading a MIP.
        highs.clearModel();
        expect(highs.numCol, equals(0));
        expect(highs.numRow, equals(0));
        expect(highs.options.presolve, equals('off'));

        highs.passMip(
          colCost: [8.0, 5.0, 3.0, 11.0, 7.0],
          colLower: List.filled(5, 0.0),
          colUpper: List.filled(5, 1.0),
          rowLower: [-double.infinity],
          rowUpper: [11.0],
          a: Matrix.fromDense([
            [4.0, 3.0, 1.0, 5.0, 4.0],
          ]),
          integrality: List.filled(5, VariableType.integer),
          sense: ObjectiveSense.maximize,
        );
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(22.0, _tol));

        // clear drops model and resets options to defaults.
        highs.clear();
        expect(highs.numCol, equals(0));
        expect(highs.numRow, equals(0));
        expect(highs.options.presolve, equals('choose'));
        expect(highs.options.outputFlag, isTrue);
      });

      test('handles kHighsStatusWarning on simplex iteration limit without '
          'throwing', () {
        final highs = _createSolver();
        highs.options.presolve = 'off';
        highs.options.simplexIterationLimit = 1;
        _passCanonicalModel(highs, sense: ObjectiveSense.minimize);

        // HiGHS returns kHighsStatusWarning when hitting iteration limit;
        // Solver.run() must not throw and should return iterationLimit.
        final status = highs.run();
        expect(status, equals(ModelStatus.iterationLimit));
        expect(highs.modelStatus, equals(ModelStatus.iterationLimit));
      });
    });

    group('incremental model building', () {
      test('Docs.py Variant A: single addCol + addRow with default bounds', () {
        final highs = _createSolver();

        final x0 = highs.addCol(cost: 1.0, lower: 0.0, upper: 4.0);
        final x1 = highs.addCol(cost: 1.0, lower: 1.0, upper: double.infinity);
        expect(x0, equals(0));
        expect(x1, equals(1));

        final r0 = highs.addRow(upper: 7.0, indices: [x1], values: [1.0]);
        final r1 = highs.addRow(
          lower: 5.0,
          upper: 15.0,
          indices: [x0, x1],
          values: [1.0, 2.0],
        );
        final r2 = highs.addRow(
          lower: 6.0,
          indices: [x0, x1],
          values: [3.0, 2.0],
        );
        expect([r0, r1, r2], equals([0, 1, 2]));

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(2.75, _tol));

        final sol = highs.solution;
        _expectVectorCloseTo(sol.colValue, [0.5, 2.25]);
        _expectVectorCloseTo(sol.rowValue, [2.25, 5.0, 6.0]);
        _expectVectorCloseTo(sol.colDual!, [0.0, 0.0]);
        _expectVectorCloseTo(sol.rowDual!, [0.0, 0.25, 0.25]);
      });

      test('Docs.py / call_highs_from_c Variant B: batch addCols + addRows '
          'matches raw Highs_addCols + Highs_addRows', () {
        final csr = Matrix.fromDense(
          _canonicalDenseA,
          format: MatrixFormat.rowwise,
        );

        final highs = _createSolver();
        highs.addCols(
          cost: _canonicalColCost,
          lower: _canonicalColLower,
          upper: _canonicalColUpper,
        );
        highs.addRows(
          lower: _canonicalRowLower,
          upper: _canonicalRowUpper,
          a: csr,
        );

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(2.75, _tol));
        final wrapperSol = highs.solution;
        _expectVectorCloseTo(wrapperSol.colValue, [0.5, 2.25]);
        _expectVectorCloseTo(wrapperSol.rowValue, [2.25, 5.0, 6.0]);
        _expectVectorCloseTo(wrapperSol.rowDual!, [0.0, 0.25, 0.25]);

        // Raw FFI parity with Highs_addCols + Highs_addRows.
        final rawHighs = _createSolver();
        using((arena) {
          final colCostPtr = arena<ffi.Double>(2)
            ..asTypedList(2).setAll(0, _canonicalColCost);
          final colLowerPtr = arena<ffi.Double>(2)
            ..asTypedList(2).setAll(0, _canonicalColLower);
          final colUpperPtr = arena<ffi.Double>(2)
            ..asTypedList(2).setAll(0, _canonicalColUpper);
          final rowLowerPtr = arena<ffi.Double>(3)
            ..asTypedList(3).setAll(0, _canonicalRowLower);
          final rowUpperPtr = arena<ffi.Double>(3)
            ..asTypedList(3).setAll(0, _canonicalRowUpper);
          final aStartPtr = arena<HighsInt>(csr.start.length);
          for (var i = 0; i < csr.start.length; i++) {
            aStartPtr[i] = csr.start[i];
          }
          final aIndexPtr = arena<HighsInt>(csr.index.length);
          for (var i = 0; i < csr.index.length; i++) {
            aIndexPtr[i] = csr.index[i];
          }
          final aValuePtr = arena<ffi.Double>(csr.value.length)
            ..asTypedList(csr.value.length).setAll(0, csr.value);

          expect(
            Highs_addCols(
              rawHighs.pointer,
              2,
              colCostPtr,
              colLowerPtr,
              colUpperPtr,
              0,
              ffi.nullptr,
              ffi.nullptr,
              ffi.nullptr,
            ),
            equals(kHighsStatusOk),
          );
          expect(
            Highs_addRows(
              rawHighs.pointer,
              3,
              rowLowerPtr,
              rowUpperPtr,
              csr.nnz,
              aStartPtr,
              aIndexPtr,
              aValuePtr,
            ),
            equals(kHighsStatusOk),
          );
        });

        expect(rawHighs.run(), equals(ModelStatus.optimal));
        expect(rawHighs.objectiveValue, closeTo(highs.objectiveValue, _tol));
        final rawSol = rawHighs.solution;
        _expectVectorCloseTo(rawSol.colValue, wrapperSol.colValue);
        _expectVectorCloseTo(rawSol.rowValue, wrapperSol.rowValue);
        _expectVectorCloseTo(rawSol.colDual!, wrapperSol.colDual!);
        _expectVectorCloseTo(rawSol.rowDual!, wrapperSol.rowDual!);
      });

      test('distillation.py LP + Gomory cutting plane', () {
        final highs = _createSolver();
        highs.addCols(
          cost: [8.0, 10.0],
          lower: [0.0, 0.0],
          upper: [double.infinity, double.infinity],
        );
        highs.addRows(
          lower: [7.0, 12.0, 6.0],
          upper: [double.infinity, double.infinity, double.infinity],
          a: Matrix.fromDense([
            [2.0, 2.0],
            [3.0, 4.0],
            [2.0, 1.0],
          ], format: MatrixFormat.rowwise),
        );

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(31.2, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [2.4, 1.2]);

        // Add Gomory cutting plane: TypeA + TypeB >= 4.
        final cutRow = highs.addRow(
          lower: 4.0,
          indices: [0, 1],
          values: [1.0, 1.0],
        );
        expect(cutRow, equals(3));

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(32.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [4.0, 0.0]);
        _expectVectorCloseTo(highs.solution.rowValue, [8.0, 12.0, 8.0, 4.0]);
      });

      test('column-generation style: row-first addRows then CSC addCols '
          'matches passLp', () {
        const denseA = [
          [2.0, 2.0],
          [3.0, 4.0],
          [2.0, 1.0],
        ];
        const colCost = [8.0, 10.0];
        const colLower = [0.0, 0.0];
        const colUpper = [double.infinity, double.infinity];
        const rowLower = [7.0, 12.0, 6.0];
        const rowUpper = [double.infinity, double.infinity, double.infinity];

        final incremental = _createSolver();
        incremental.addRows(lower: rowLower, upper: rowUpper);
        incremental.addCols(
          cost: colCost,
          lower: colLower,
          upper: colUpper,
          a: Matrix.fromDense(denseA, format: MatrixFormat.colwise),
        );

        final oneShot = _createSolver();
        oneShot.passLp(
          colCost: colCost,
          colLower: colLower,
          colUpper: colUpper,
          rowLower: rowLower,
          rowUpper: rowUpper,
          a: Matrix.fromDense(denseA, format: MatrixFormat.colwise),
        );

        expect(incremental.run(), equals(ModelStatus.optimal));
        expect(oneShot.run(), equals(ModelStatus.optimal));
        expect(incremental.objectiveValue, closeTo(31.2, _tol));
        expect(
          incremental.objectiveValue,
          closeTo(oneShot.objectiveValue, _tol),
        );

        final incSol = incremental.solution;
        final refSol = oneShot.solution;
        _expectVectorCloseTo(incSol.colValue, [2.4, 1.2]);
        _expectVectorCloseTo(incSol.colValue, refSol.colValue);
        _expectVectorCloseTo(incSol.rowValue, refSol.rowValue);
        _expectVectorCloseTo(incSol.colDual!, refSol.colDual!);
        _expectVectorCloseTo(incSol.rowDual!, refSol.rowDual!);
      });

      test('incremental cutting plane on knapsack 0-1 MIP', () {
        final highs = _createSolver();
        highs.passMip(
          colCost: [8.0, 5.0, 3.0, 11.0, 7.0],
          colLower: List.filled(5, 0.0),
          colUpper: List.filled(5, 1.0),
          rowLower: [-double.infinity],
          rowUpper: [11.0],
          a: Matrix.fromDense([
            [4.0, 3.0, 1.0, 5.0, 4.0],
          ]),
          integrality: List.filled(5, VariableType.integer),
          sense: ObjectiveSense.maximize,
        );

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(22.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [
          1.0,
          0.0,
          1.0,
          1.0,
          0.0,
        ]);

        // Add conflict cut forbidding selecting both item 0 and item 3.
        final cutRow = highs.addRow(
          upper: 1.0,
          indices: [0, 3],
          values: [1.0, 1.0],
        );
        expect(cutRow, equals(1));

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(21.0, _tol));
        final sol = highs.solution;
        _expectIntegral(sol.colValue);
        _expectVectorCloseTo(sol.colValue, [0.0, 0.0, 1.0, 1.0, 1.0]);
        // Weight: 1 + 5 + 4 = 10 <= 11; conflict: x0 + x3 = 1 <= 1.
        _expectVectorCloseTo(sol.rowValue, [10.0, 1.0]);
        expect(sol.colDual, isNull);
        expect(sol.rowDual, isNull);
      });
    });

    group('in-place model modification', () {
      test('call_highs_from_c full_api sequence matches raw C FFI', () {
        final csr = Matrix.fromDense(
          _canonicalDenseA,
          format: MatrixFormat.rowwise,
        );

        // Stage 1: build LP incrementally via addCols + addRows, solve min.
        final highs = _createSolver();
        highs.addCols(
          cost: _canonicalColCost,
          lower: _canonicalColLower,
          upper: _canonicalColUpper,
        );
        highs.addRows(
          lower: _canonicalRowLower,
          upper: _canonicalRowUpper,
          a: csr,
        );
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(2.75, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [0.5, 2.25]);

        // Stage 2: switch to maximize and set offset = 3.0, re-solve LP.
        highs.objectiveSense = ObjectiveSense.maximize;
        highs.objectiveOffset = _canonicalOffset;
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(12.5, _tol));
        final lpSol = highs.solution;
        _expectVectorCloseTo(lpSol.colValue, [4.0, 5.5]);
        _expectVectorCloseTo(lpSol.rowValue, [5.5, 15.0, 23.0]);

        // Stage 3: set integrality on both columns, re-solve MIP.
        highs.changeColsIntegrality(
          cols: [0, 1],
          integrality: [VariableType.integer, VariableType.integer],
        );
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(12.0, _tol));
        final mipSol = highs.solution;
        _expectIntegral(mipSol.colValue);
        expect(
          mipSol.colValue[0] + mipSol.colValue[1] + _canonicalOffset,
          closeTo(12.0, _tol),
        );
        expect(mipSol.colDual, isNull);
        expect(mipSol.rowDual, isNull);

        // Raw C FFI parity over the exact same full_api sequence.
        final rawHighs = _createSolver();
        using((arena) {
          final colCostPtr = arena<ffi.Double>(2)
            ..asTypedList(2).setAll(0, _canonicalColCost);
          final colLowerPtr = arena<ffi.Double>(2)
            ..asTypedList(2).setAll(0, _canonicalColLower);
          final colUpperPtr = arena<ffi.Double>(2)
            ..asTypedList(2).setAll(0, _canonicalColUpper);
          final rowLowerPtr = arena<ffi.Double>(3)
            ..asTypedList(3).setAll(0, _canonicalRowLower);
          final rowUpperPtr = arena<ffi.Double>(3)
            ..asTypedList(3).setAll(0, _canonicalRowUpper);
          final aStartPtr = arena<HighsInt>(csr.start.length);
          for (var i = 0; i < csr.start.length; i++) {
            aStartPtr[i] = csr.start[i];
          }
          final aIndexPtr = arena<HighsInt>(csr.index.length);
          for (var i = 0; i < csr.index.length; i++) {
            aIndexPtr[i] = csr.index[i];
          }
          final aValuePtr = arena<ffi.Double>(csr.value.length)
            ..asTypedList(csr.value.length).setAll(0, csr.value);

          expect(
            Highs_addCols(
              rawHighs.pointer,
              2,
              colCostPtr,
              colLowerPtr,
              colUpperPtr,
              0,
              ffi.nullptr,
              ffi.nullptr,
              ffi.nullptr,
            ),
            equals(kHighsStatusOk),
          );
          expect(
            Highs_addRows(
              rawHighs.pointer,
              3,
              rowLowerPtr,
              rowUpperPtr,
              csr.nnz,
              aStartPtr,
              aIndexPtr,
              aValuePtr,
            ),
            equals(kHighsStatusOk),
          );
          expect(rawHighs.run(), equals(ModelStatus.optimal));
          expect(rawHighs.objectiveValue, closeTo(2.75, _tol));

          expect(
            Highs_changeObjectiveSense(
              rawHighs.pointer,
              kHighsObjSenseMaximize,
            ),
            equals(kHighsStatusOk),
          );
          expect(
            Highs_changeObjectiveOffset(rawHighs.pointer, _canonicalOffset),
            equals(kHighsStatusOk),
          );
          expect(rawHighs.run(), equals(ModelStatus.optimal));
          expect(rawHighs.objectiveValue, closeTo(12.5, _tol));
          final rawLpSol = rawHighs.solution;
          _expectVectorCloseTo(rawLpSol.colValue, lpSol.colValue);
          _expectVectorCloseTo(rawLpSol.rowValue, lpSol.rowValue);
          _expectVectorCloseTo(rawLpSol.colDual!, lpSol.colDual!);
          _expectVectorCloseTo(rawLpSol.rowDual!, lpSol.rowDual!);

          final setPtr = arena<HighsInt>(2)
            ..[0] = 0
            ..[1] = 1;
          final intPtr = arena<HighsInt>(2)
            ..[0] = kHighsVarTypeInteger
            ..[1] = kHighsVarTypeInteger;
          expect(
            Highs_changeColsIntegralityBySet(
              rawHighs.pointer,
              2,
              setPtr,
              intPtr,
            ),
            equals(kHighsStatusOk),
          );
          expect(rawHighs.run(), equals(ModelStatus.optimal));
          expect(rawHighs.objectiveValue, closeTo(highs.objectiveValue, _tol));
          final rawMipSol = rawHighs.solution;
          _expectVectorCloseTo(rawMipSol.colValue, mipSol.colValue);
          _expectVectorCloseTo(rawMipSol.rowValue, mipSol.rowValue);
          expect(rawMipSol.colDual, isNull);
          expect(rawMipSol.rowDual, isNull);
        });
      });

      test(
        'distillation.py 3-stage LP -> MIP -> relaxed LP with Gomory cut',
        () {
          const denseA = [
            [2.0, 2.0],
            [3.0, 4.0],
            [2.0, 1.0],
          ];
          const colCost = [8.0, 10.0];
          const colLower = [0.0, 0.0];
          const colUpper = [double.infinity, double.infinity];
          const rowLower = [7.0, 12.0, 6.0];
          const rowUpper = [double.infinity, double.infinity, double.infinity];

          final highs = _createSolver();
          highs.addCols(cost: colCost, lower: colLower, upper: colUpper);
          highs.addRows(
            lower: rowLower,
            upper: rowUpper,
            a: Matrix.fromDense(denseA, format: MatrixFormat.rowwise),
          );

          // Stage 1: continuous LP relaxation.
          expect(highs.run(), equals(ModelStatus.optimal));
          expect(highs.objectiveValue, closeTo(31.2, _tol));
          _expectVectorCloseTo(highs.solution.colValue, [2.4, 1.2]);
          expect(highs.solution.colDual, isNotNull);

          // Stage 2: enforce integrality in-place and solve as MIP.
          highs.changeColsIntegrality(
            cols: [0, 1],
            integrality: [VariableType.integer, VariableType.integer],
          );
          expect(highs.run(), equals(ModelStatus.optimal));
          expect(highs.objectiveValue, closeTo(32.0, _tol));
          _expectVectorCloseTo(highs.solution.colValue, [4.0, 0.0]);
          expect(highs.solution.colDual, isNull);
          expect(highs.solution.rowDual, isNull);

          // Stage 3: clear integrality, add Gomory cut x0 + x1 >= 4, solve LP.
          highs.clearIntegrality();
          final cutRow = highs.addRow(
            lower: 4.0,
            indices: [0, 1],
            values: [1.0, 1.0],
          );
          expect(cutRow, equals(3));

          expect(highs.run(), equals(ModelStatus.optimal));
          expect(highs.objectiveValue, closeTo(32.0, _tol));
          final cutSol = highs.solution;
          _expectVectorCloseTo(cutSol.colValue, [4.0, 0.0]);
          _expectVectorCloseTo(cutSol.rowValue, [8.0, 12.0, 8.0, 4.0]);
          expect(cutSol.colDual, isNotNull);
          expect(cutSol.rowDual, isNotNull);
          _expectLpKktInvariants(
            colCost: colCost,
            colLower: colLower,
            colUpper: colUpper,
            rowLower: [...rowLower, 4.0],
            rowUpper: [...rowUpper, double.infinity],
            denseA: [
              ...denseA,
              [1.0, 1.0],
            ],
            sense: ObjectiveSense.minimize,
            offset: 0.0,
            objectiveValue: highs.objectiveValue,
            sol: cutSol,
          );
        },
      );

      test('incremental LP-to-MIP via addCols and addCol integrality', () {
        // Stage 1: build and solve continuous LP.
        // minimize 5*x0 + 4*x1
        // s.t.     x0 + x1 >= 3.5
        //          x0 >= 0, x1 in [0, 2]
        // LP optimal: x0 = 1.5, x1 = 2.0, obj = 15.5.
        final highs = _createSolver();
        highs.addRows(lower: [3.5], upper: [double.infinity]);
        highs.addCols(
          cost: [5.0, 4.0],
          lower: [0.0, 0.0],
          upper: [double.infinity, 2.0],
          a: Matrix.fromDense([
            [1.0, 1.0],
          ], format: MatrixFormat.colwise),
        );
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(15.5, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [1.5, 2.0]);
        expect(highs.solution.colDual, isNotNull);

        // Stage 2: append an integer column via addCol and a mixed batch via
        // addCols, transitioning the model into a MIP.
        // x2 (integer, cost 3.0) covers row 0 with coeff 1.0, bounds [0, 5].
        // x3 (integer, cost 1.0) + x4 (continuous, cost 2.0) cover a new row
        // x3 + x4 >= 1.5 with x3 in [0, 5], x4 in [0, 0.25].
        // Optimal MIP: x0 = 0, x1 = 0.5 (cost 2.0), x2 = 3 (cost 9.0) -> 11.0
        // plus x3 = 2 (cost 2.0), x4 = 0 -> total obj = 13.0.
        final x2 = highs.addCol(
          cost: 3.0,
          lower: 0.0,
          upper: 5.0,
          indices: [0],
          values: [1.0],
          integrality: VariableType.integer,
        );
        expect(x2, equals(2));

        highs.addRow(lower: 1.5);
        highs.addCols(
          cost: [1.0, 2.0],
          lower: [0.0, 0.0],
          upper: [5.0, 0.25],
          a: Matrix.fromDense([
            [0.0, 0.0],
            [1.0, 1.0],
          ], format: MatrixFormat.colwise),
          integrality: [VariableType.integer, VariableType.continuous],
        );

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(13.0, _tol));
        final mipSol = highs.solution;
        _expectVectorCloseTo(mipSol.colValue, [0.0, 0.5, 3.0, 2.0, 0.0]);
        expect(mipSol.colDual, isNull);
        expect(mipSol.rowDual, isNull);
      });

      test('chip0.py in-place LP re-optimization and deletion', () {
        final highs = _createSolver();
        highs.passLp(
          colCost: [10.0, 25.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [-double.infinity, -double.infinity],
          rowUpper: [80.0, 120.0],
          a: Matrix.fromDense([
            [1.0, 2.0],
            [1.0, 4.0],
          ]),
          sense: ObjectiveSense.maximize,
        );
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(900.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [40.0, 20.0]);

        // Tighten row 0: x0 + 2*x1 <= 60 -> optimal (0, 30), obj = 750.
        highs.changeRowBounds(0, lower: -double.infinity, upper: 60.0);
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(750.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [0.0, 30.0]);

        // Raise x0 profit to 15 -> optimal (60, 0), obj = 900.
        highs.changeColCost(0, 15.0);
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(900.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [60.0, 0.0]);

        // Change A[0, 1] from 2.0 to 1.0: x0 + x1 <= 60, x0 + 4*x1 <= 120.
        // Optimal at intersection (40, 20), obj = 15*40 + 25*20 = 1100.
        highs.changeCoeff(0, 1, 1.0);
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(1100.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [40.0, 20.0]);
        _expectLpKktInvariants(
          colCost: [15.0, 25.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [-double.infinity, -double.infinity],
          rowUpper: [60.0, 120.0],
          denseA: [
            [1.0, 1.0],
            [1.0, 4.0],
          ],
          sense: ObjectiveSense.maximize,
          offset: 0.0,
          objectiveValue: highs.objectiveValue,
          sol: highs.solution,
        );

        // Delete row 1 -> only x0 + x1 <= 60 remains -> optimal (0, 60), 1500.
        highs.deleteRows([1]);
        expect(highs.numRow, equals(1));
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(1500.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [0.0, 60.0]);
        _expectLpKktInvariants(
          colCost: [15.0, 25.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [-double.infinity],
          rowUpper: [60.0],
          denseA: [
            [1.0, 1.0],
          ],
          sense: ObjectiveSense.maximize,
          offset: 0.0,
          objectiveValue: highs.objectiveValue,
          sol: highs.solution,
        );

        // Delete col 1 -> only x0 <= 60 with cost 15 -> optimal (60), obj 900.
        highs.deleteCols([1]);
        expect(highs.numCol, equals(1));
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(900.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, [60.0]);
        _expectLpKktInvariants(
          colCost: [15.0],
          colLower: [0.0],
          colUpper: [double.infinity],
          rowLower: [-double.infinity],
          rowUpper: [60.0],
          denseA: [
            [1.0],
          ],
          sense: ObjectiveSense.maximize,
          offset: 0.0,
          objectiveValue: highs.objectiveValue,
          sol: highs.solution,
        );
      });
    });

    group('warm starting', () {
      Solver createKnapsackMip() {
        final highs = _createSolver();
        highs.passMip(
          colCost: [8.0, 5.0, 3.0, 11.0, 7.0],
          colLower: List.filled(5, 0.0),
          colUpper: List.filled(5, 1.0),
          rowLower: [-double.infinity],
          rowUpper: [11.0],
          a: Matrix.fromDense([
            [4.0, 3.0, 1.0, 5.0, 4.0],
          ]),
          integrality: List.filled(5, VariableType.integer),
          sense: ObjectiveSense.maximize,
        );
        return highs;
      }

      Solver createDistillationLp() {
        final highs = _createSolver();
        highs.passLp(
          colCost: [8.0, 10.0],
          colLower: [0.0, 0.0],
          colUpper: [double.infinity, double.infinity],
          rowLower: [7.0, 12.0, 6.0],
          rowUpper: [double.infinity, double.infinity, double.infinity],
          a: Matrix.fromDense([
            [2.0, 2.0],
            [3.0, 4.0],
            [2.0, 1.0],
          ]),
        );
        return highs;
      }

      test('knapsack.py full and partial MIP warm-start sequence', () {
        const expectedCol = [1.0, 0.0, 1.0, 1.0, 0.0];
        final highs = createKnapsackMip();

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(22.0, _tol));
        final sol = highs.solution;
        _expectVectorCloseTo(sol.colValue, expectedCol);

        // Full primal warm start.
        highs.clearSolver();
        highs.solution = Solution(colValue: sol.colValue);
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(22.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, expectedCol);

        // Partial optimal warm start.
        highs.clearSolver();
        highs.setSparseSolution(cols: [0, 3], values: [1.0, 1.0]);
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(22.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, expectedCol);

        // Suboptimal partial warm start still reaches true optimum.
        highs.clearSolver();
        highs.setSparseSolution(cols: [0, 4], values: [1.0, 1.0]);
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(22.0, _tol));
        _expectVectorCloseTo(highs.solution.colValue, expectedCol);
      });

      test('cross-solver LP basis transfer and logical basis reset '
          '(distillation.py)', () {
        final s1 = createDistillationLp();
        expect(s1.run(), equals(ModelStatus.optimal));
        expect(s1.objectiveValue, closeTo(31.2, _tol));
        final basis = s1.basis;

        final s2 = createDistillationLp();
        s2.basis = basis;
        expect(s2.run(), equals(ModelStatus.optimal));
        expect(s2.objectiveValue, closeTo(31.2, _tol));
        expect(s2.info.simplexIterationCount, equals(0));
        expect(s2.info.basisValidity, isTrue);
        _expectVectorCloseTo(s2.solution.colValue, [2.4, 1.2]);

        // Reset to logical basis and solve cleanly from scratch.
        s2.setLogicalBasis();
        expect(s2.info.basisValidity, isFalse);
        expect(s2.run(), equals(ModelStatus.optimal));
        expect(s2.objectiveValue, closeTo(31.2, _tol));
        expect(s2.info.basisValidity, isTrue);
        _expectVectorCloseTo(s2.solution.colValue, [2.4, 1.2]);
      });

      test('raw FFI parity for Highs_getBasis, Highs_setBasis, and '
          'Highs_setSparseSolution', () {
        // Basis parity on distillation LP.
        final s1 = createDistillationLp();
        expect(s1.run(), equals(ModelStatus.optimal));
        final wrapperBasis = s1.basis;

        using((arena) {
          final rawColStatus = arena<HighsInt>(2);
          final rawRowStatus = arena<HighsInt>(3);
          expect(
            Highs_getBasis(s1.pointer, rawColStatus, rawRowStatus),
            equals(kHighsStatusOk),
          );
          expect([
            for (var i = 0; i < 2; i++) BasisStatus.fromValue(rawColStatus[i]),
          ], equals(wrapperBasis.colStatus));
          expect([
            for (var i = 0; i < 3; i++) BasisStatus.fromValue(rawRowStatus[i]),
          ], equals(wrapperBasis.rowStatus));

          final sWrap = createDistillationLp();
          final sRaw = createDistillationLp();
          sWrap.basis = wrapperBasis;
          expect(
            Highs_setBasis(sRaw.pointer, rawColStatus, rawRowStatus),
            equals(kHighsStatusOk),
          );

          expect(sWrap.run(), equals(ModelStatus.optimal));
          expect(sRaw.run(), equals(ModelStatus.optimal));
          expect(sWrap.info.simplexIterationCount, equals(0));
          expect(sRaw.info.simplexIterationCount, equals(0));
          expect(sWrap.objectiveValue, closeTo(sRaw.objectiveValue, _tol));
          _expectVectorCloseTo(sWrap.solution.colValue, sRaw.solution.colValue);
          _expectVectorCloseTo(sWrap.solution.rowDual!, sRaw.solution.rowDual!);
        });

        // Sparse solution parity on knapsack MIP.
        final mipWrap = createKnapsackMip();
        final mipRaw = createKnapsackMip();
        mipWrap.setSparseSolution(cols: [0, 3], values: [1.0, 1.0]);
        using((arena) {
          final colsPtr = arena<HighsInt>(2)
            ..[0] = 0
            ..[1] = 3;
          final valuesPtr = arena<ffi.Double>(2)
            ..[0] = 1.0
            ..[1] = 1.0;
          expect(
            Highs_setSparseSolution(mipRaw.pointer, 2, colsPtr, valuesPtr),
            equals(kHighsStatusOk),
          );
        });
        expect(mipWrap.run(), equals(ModelStatus.optimal));
        expect(mipRaw.run(), equals(ModelStatus.optimal));
        expect(mipWrap.objectiveValue, closeTo(mipRaw.objectiveValue, _tol));
        _expectVectorCloseTo(
          mipWrap.solution.colValue,
          mipRaw.solution.colValue,
        );
      });
    });

    group('file I/O and naming', () {
      Directory createTempDir() {
        final dir = Directory.systemTemp.createTempSync('highs_int_io_');
        addTearDown(() {
          if (dir.existsSync()) {
            dir.deleteSync(recursive: true);
          }
        });
        return dir;
      }

      test('distillation.py named LP .lp and .mps round-trip and solution '
          'writing', () {
        const denseA = [
          [2.0, 2.0],
          [3.0, 4.0],
          [2.0, 1.0],
        ];
        const colCost = [8.0, 10.0];
        const colLower = [0.0, 0.0];
        const colUpper = [double.infinity, double.infinity];
        const rowLower = [7.0, 12.0, 6.0];
        const rowUpper = [double.infinity, double.infinity, double.infinity];
        const colNames = ['TypeA', 'TypeB'];
        const rowNames = ['Product1', 'Product2', 'Product3'];

        final dir = createTempDir();
        final original = _createSolver();
        original.passLp(
          colCost: colCost,
          colLower: colLower,
          colUpper: colUpper,
          rowLower: rowLower,
          rowUpper: rowUpper,
          a: Matrix.fromDense(denseA),
        );
        original.setModelName('distillation');
        for (var j = 0; j < colNames.length; j++) {
          original.setColName(j, colNames[j]);
        }
        for (var i = 0; i < rowNames.length; i++) {
          original.setRowName(i, rowNames[i]);
        }

        for (final ext in ['lp', 'mps']) {
          final modelPath = '${dir.path}/distillation.$ext';
          original.writeModel(modelPath);

          final loaded = _createSolver();
          loaded.readModel(modelPath);
          expect(loaded.numCol, equals(2));
          expect(loaded.numRow, equals(3));
          for (var j = 0; j < colNames.length; j++) {
            expect(loaded.getColName(j), equals(colNames[j]));
            expect(loaded.getColByName(colNames[j]), equals(j));
          }
          for (var i = 0; i < rowNames.length; i++) {
            expect(loaded.getRowName(i), equals(rowNames[i]));
            expect(loaded.getRowByName(rowNames[i]), equals(i));
          }

          expect(loaded.run(), equals(ModelStatus.optimal));
          expect(loaded.objectiveValue, closeTo(31.2, _tol));
          final sol = loaded.solution;
          _expectVectorCloseTo(sol.colValue, [2.4, 1.2]);
          _expectLpKktInvariants(
            colCost: colCost,
            colLower: colLower,
            colUpper: colUpper,
            rowLower: rowLower,
            rowUpper: rowUpper,
            denseA: denseA,
            sense: ObjectiveSense.minimize,
            offset: 0.0,
            objectiveValue: loaded.objectiveValue,
            sol: sol,
          );

          final rawSolPath = '${dir.path}/distillation_${ext}_raw.sol';
          final prettySolPath = '${dir.path}/distillation_${ext}_pretty.sol';
          loaded.writeSolution(rawSolPath);
          loaded.writeSolutionPretty(prettySolPath);
          for (final text in [
            File(rawSolPath).readAsStringSync(),
            File(prettySolPath).readAsStringSync(),
          ]) {
            expect(text, contains('Optimal'));
            for (final name in [...colNames, ...rowNames]) {
              expect(text, contains(name));
            }
          }
        }
      });

      test('knapsack.py named 0-1 MIP .mps and .lp round-trip', () {
        const colNames = ['item0', 'item1', 'item2', 'item3', 'item4'];
        final dir = createTempDir();

        final original = _createSolver();
        original.passMip(
          colCost: [8.0, 5.0, 3.0, 11.0, 7.0],
          colLower: List.filled(5, 0.0),
          colUpper: List.filled(5, 1.0),
          rowLower: [-double.infinity],
          rowUpper: [11.0],
          a: Matrix.fromDense([
            [4.0, 3.0, 1.0, 5.0, 4.0],
          ]),
          integrality: List.filled(5, VariableType.integer),
          sense: ObjectiveSense.maximize,
        );
        original.setModelName('knapsack');
        for (var j = 0; j < colNames.length; j++) {
          original.setColName(j, colNames[j]);
        }
        original.setRowName(0, 'weight_limit');

        for (final ext in ['mps', 'lp']) {
          final modelPath = '${dir.path}/knapsack.$ext';
          original.writeModel(modelPath);

          final loaded = _createSolver();
          loaded.readModel(modelPath);
          expect(loaded.numCol, equals(5));
          expect(loaded.numRow, equals(1));
          for (var j = 0; j < colNames.length; j++) {
            expect(loaded.getColIntegrality(j), equals(VariableType.integer));
            expect(loaded.getColName(j), equals(colNames[j]));
            expect(loaded.getColByName(colNames[j]), equals(j));
          }
          expect(loaded.getRowName(0), equals('weight_limit'));
          expect(loaded.getRowByName('weight_limit'), equals(0));

          expect(loaded.run(), equals(ModelStatus.optimal));
          expect(loaded.objectiveValue, closeTo(22.0, _tol));
          final sol = loaded.solution;
          _expectVectorCloseTo(sol.colValue, [1.0, 0.0, 1.0, 1.0, 0.0]);
          expect(sol.colDual, isNull);
          expect(sol.rowDual, isNull);
        }
      });

      test('raw FFI parity for naming and model file I/O', () {
        final dir = createTempDir();
        final sWrap = _createSolver();
        final sRaw = _createSolver();
        _passCanonicalModel(sWrap);
        _passCanonicalModel(sRaw);

        sWrap.setColName(0, 'x_alpha');
        sWrap.setColName(1, 'x_beta');
        final wrapPath = '${dir.path}/wrap.mps';
        final rawPath = '${dir.path}/raw.mps';
        sWrap.writeModel(wrapPath);

        using((arena) {
          final n0 = 'x_alpha'.toNativeUtf8(allocator: arena).cast<ffi.Char>();
          final n1 = 'x_beta'.toNativeUtf8(allocator: arena).cast<ffi.Char>();
          expect(
            Highs_passColName(sRaw.pointer, 0, n0),
            equals(kHighsStatusOk),
          );
          expect(
            Highs_passColName(sRaw.pointer, 1, n1),
            equals(kHighsStatusOk),
          );

          final buf = arena<ffi.Char>(kHighsMaximumStringLength);
          expect(
            Highs_getColName(sRaw.pointer, 0, buf),
            equals(kHighsStatusOk),
          );
          expect(buf.cast<Utf8>().toDartString(), equals(sWrap.getColName(0)));

          final outCol = arena<HighsInt>();
          expect(
            Highs_getColByName(sRaw.pointer, n1, outCol),
            equals(kHighsStatusOk),
          );
          expect(outCol.value, equals(sWrap.getColByName('x_beta')));

          final rawPathPtr = rawPath
              .toNativeUtf8(allocator: arena)
              .cast<ffi.Char>();
          expect(
            Highs_writeModel(sRaw.pointer, rawPathPtr),
            anyOf(equals(kHighsStatusOk), equals(kHighsStatusWarning)),
          );

          final loadedWrap = _createSolver();
          final loadedRaw = _createSolver();
          loadedWrap.readModel(wrapPath);
          expect(
            Highs_readModel(loadedRaw.pointer, rawPathPtr),
            equals(kHighsStatusOk),
          );

          expect(loadedWrap.run(), equals(ModelStatus.optimal));
          expect(loadedRaw.run(), equals(ModelStatus.optimal));
          expect(
            loadedWrap.objectiveValue,
            closeTo(loadedRaw.objectiveValue, _tol),
          );
          _expectVectorCloseTo(
            loadedWrap.solution.colValue,
            loadedRaw.solution.colValue,
          );
          expect(loadedWrap.getColName(0), equals(loadedRaw.getColName(0)));
          expect(loadedWrap.getColName(1), equals(loadedRaw.getColName(1)));
        });
      });
    });

    group('infeasibility diagnosis', () {
      test(
        'call_highs_from_python infeasible LP IIS matches raw Highs_getIis',
        () {
          // 0 <= x, y <= 1, r0: x + y <= 0.5, r1: x + y >= 2.0.
          void passConflictingLp(Solver s) {
            s.passLp(
              colCost: [1.0, 1.0],
              colLower: [0.0, 0.0],
              colUpper: [1.0, 1.0],
              rowLower: [-double.infinity, 2.0],
              rowUpper: [0.5, double.infinity],
              a: Matrix.fromDense([
                [1.0, 1.0],
                [1.0, 1.0],
              ]),
            );
          }

          for (final strategy in [
            kHighsIisStrategyFromLpRowPriority,
            kHighsIisStrategyFromLpColPriority,
          ]) {
            final sWrap = _createSolver();
            final sRaw = _createSolver();
            passConflictingLp(sWrap);
            passConflictingLp(sRaw);
            sWrap.options.iisStrategy = strategy;
            sRaw.options.iisStrategy = strategy;

            expect(sWrap.run(), equals(ModelStatus.infeasible));
            expect(sRaw.run(), equals(ModelStatus.infeasible));

            final iis = sWrap.getIis();
            expect(iis.colIndex, equals([0, 1]));
            expect(iis.rowIndex, equals([0, 1]));
            expect(
              iis.colBound,
              equals([IisBoundStatus.free, IisBoundStatus.free]),
            );
            expect(
              iis.rowBound,
              equals([IisBoundStatus.upper, IisBoundStatus.lower]),
            );
            expect(
              iis.colStatus,
              equals([IisStatus.inConflict, IisStatus.inConflict]),
            );
            expect(
              iis.rowStatus,
              equals([IisStatus.inConflict, IisStatus.inConflict]),
            );

            using((arena) {
              final iisNumCol = arena<HighsInt>();
              final iisNumRow = arena<HighsInt>();
              final colIdx = arena<HighsInt>(2);
              final rowIdx = arena<HighsInt>(2);
              final colBnd = arena<HighsInt>(2);
              final rowBnd = arena<HighsInt>(2);
              final colSt = arena<HighsInt>(2);
              final rowSt = arena<HighsInt>(2);
              expect(
                Highs_getIis(
                  sRaw.pointer,
                  iisNumCol,
                  iisNumRow,
                  colIdx,
                  rowIdx,
                  colBnd,
                  rowBnd,
                  colSt,
                  rowSt,
                ),
                equals(kHighsStatusOk),
              );
              expect([
                for (var i = 0; i < iisNumCol.value; i++) colIdx[i],
              ], equals(iis.colIndex));
              expect([
                for (var i = 0; i < iisNumRow.value; i++) rowIdx[i],
              ], equals(iis.rowIndex));
              expect([
                for (var i = 0; i < iisNumCol.value; i++)
                  IisBoundStatus.fromValue(colBnd[i]),
              ], equals(iis.colBound));
              expect([
                for (var i = 0; i < iisNumRow.value; i++)
                  IisBoundStatus.fromValue(rowBnd[i]),
              ], equals(iis.rowBound));
              expect([
                for (var i = 0; i < 2; i++) IisStatus.fromValue(colSt[i]),
              ], equals(iis.colStatus));
              expect([
                for (var i = 0; i < 2; i++) IisStatus.fromValue(rowSt[i]),
              ], equals(iis.rowStatus));
            });
          }
        },
      );

      test('irreducible subset isolation and feasibilityRelaxation on LP', () {
        // 0 <= x0, x1 <= 10; r0: x0 + x1 <= 100 (slack);
        // r1: x0 + x1 >= 6, r2: x0 + x1 <= 2 (conflicting pair);
        // r3: x0 - x1 <= 50 (slack).
        final highs = _createSolver();
        highs.options.iisStrategy = kHighsIisStrategyFromLpRowPriority;
        highs.passLp(
          colCost: [1.0, 2.0],
          colLower: [0.0, 0.0],
          colUpper: [10.0, 10.0],
          rowLower: [-double.infinity, 6.0, -double.infinity, -double.infinity],
          rowUpper: [100.0, double.infinity, 2.0, 50.0],
          a: Matrix.fromDense([
            [1.0, 1.0],
            [1.0, 1.0],
            [1.0, 1.0],
            [1.0, -1.0],
          ]),
        );

        expect(highs.run(), equals(ModelStatus.infeasible));

        final iis = highs.getIis();
        expect(iis.rowIndex, equals([1, 2]));
        expect(
          iis.rowBound,
          equals([IisBoundStatus.lower, IisBoundStatus.upper]),
        );
        expect(
          iis.rowStatus,
          equals([
            IisStatus.notInConflict,
            IisStatus.inConflict,
            IisStatus.inConflict,
            IisStatus.notInConflict,
          ]),
        );

        // Global RHS relaxation: gap between r1 (>= 6) and r2 (<= 2) is 4.0.
        // With penalty 1.5 -> minimum weighted violation = 6.0.
        highs.feasibilityRelaxation(globalRhsPenalty: 1.5);
        expect(highs.numCol, equals(2));
        expect(highs.numRow, equals(4));
        expect(highs.modelStatus, equals(ModelStatus.infeasible));
        expect(highs.objectiveValue, closeTo(6.0, _tol));
        final rhsSol = highs.solution;
        expect(rhsSol.colDual, isNull);
        expect(rhsSol.rowDual, isNull);
        expect(rhsSol.rowValue[0], lessThanOrEqualTo(100.0 + _tol));

        // Weighted local RHS penalties: relax r1 at weight 3.0 vs r2 at
        // weight 2.0 -> cheaper to violate r2 by 4.0 -> obj = 8.0,
        // x0 + x1 = 6.0.
        highs.feasibilityRelaxation(localRhsPenalty: [-1.0, 3.0, 2.0, -1.0]);
        expect(highs.modelStatus, equals(ModelStatus.infeasible));
        expect(highs.objectiveValue, closeTo(8.0, _tol));
        final localRhsSol = highs.solution;
        expect(localRhsSol.rowValue[1], closeTo(6.0, _tol));
        expect(localRhsSol.rowValue[2], closeTo(6.0, _tol));

        // Global bound relaxation on a bound-vs-row conflict:
        // x0 in [0, 1], x1 in [0, 1], r0: x0 + x1 >= 5, r1: x0 + x1 <= 100.
        final bnd = _createSolver();
        bnd.passLp(
          colCost: [1.0, 1.0],
          colLower: [0.0, 0.0],
          colUpper: [1.0, 1.0],
          rowLower: [5.0, -double.infinity],
          rowUpper: [double.infinity, 100.0],
          a: Matrix.fromDense([
            [1.0, 1.0],
            [1.0, 1.0],
          ]),
        );
        expect(bnd.run(), equals(ModelStatus.infeasible));
        bnd.feasibilityRelaxation(globalUpperPenalty: 2.0);
        expect(bnd.modelStatus, equals(ModelStatus.infeasible));
        expect(bnd.objectiveValue, closeTo(6.0, _tol));
        expect(bnd.solution.rowValue[0], closeTo(5.0, _tol));

        // Weighted local upper penalties: x0 weight 1.0, x1 weight 4.0 ->
        // relax x0 from 1.0 to 4.0 (violation 3.0), keep x1 = 1.0 -> obj = 3.0.
        bnd.feasibilityRelaxation(localUpperPenalty: [1.0, 4.0]);
        expect(bnd.objectiveValue, closeTo(3.0, _tol));
        _expectVectorCloseTo(bnd.solution.colValue, [4.0, 1.0]);

        // Original unrelaxed models remain infeasible on re-solve.
        expect(highs.run(), equals(ModelStatus.infeasible));
        expect(bnd.run(), equals(ModelStatus.infeasible));
      });

      test('infeasible MIP feasibilityRelaxation preserves integrality and '
          'matches raw Highs_feasibilityRelaxation', () {
        // Knapsack-style 0-1 MIP with integer-only infeasibility:
        // x0, x1, x2 in {0, 1}, r0: 2*x0 + 2*x1 + 2*x2 == 3 (even LHS cannot
        // equal odd RHS; LP relaxation is feasible, MIP is infeasible).
        // Relaxing RHS with local weight 2.5 -> min violation 1.0 (sum = 2 or
        // 4), weighted violation = 2.5.
        void passInfeasibleMip(Solver s) {
          s.passMip(
            colCost: [5.0, 3.0, 4.0],
            colLower: [0.0, 0.0, 0.0],
            colUpper: [1.0, 1.0, 1.0],
            rowLower: [3.0],
            rowUpper: [3.0],
            a: Matrix.fromDense([
              [2.0, 2.0, 2.0],
            ]),
            integrality: List.filled(3, VariableType.integer),
          );
        }

        final sWrap = _createSolver();
        final sRaw = _createSolver();
        passInfeasibleMip(sWrap);
        passInfeasibleMip(sRaw);

        expect(sWrap.run(), equals(ModelStatus.infeasible));
        expect(sRaw.run(), equals(ModelStatus.infeasible));

        sWrap.feasibilityRelaxation(localRhsPenalty: [2.5]);
        expect(sWrap.modelStatus, equals(ModelStatus.infeasible));
        expect(sWrap.objectiveValue, closeTo(2.5, 1e-4));
        final wrapSol = sWrap.solution;
        expect(wrapSol.colDual, isNull);
        expect(wrapSol.rowDual, isNull);
        _expectIntegral(wrapSol.colValue);
        final wrapSum =
            2.0 *
            (wrapSol.colValue[0] + wrapSol.colValue[1] + wrapSol.colValue[2]);
        expect((wrapSum - 3.0).abs(), closeTo(1.0, 1e-4));

        using((arena) {
          final localRhs = arena<ffi.Double>(1)..value = 2.5;
          expect(
            Highs_feasibilityRelaxation(
              sRaw.pointer,
              -1.0,
              -1.0,
              -1.0,
              ffi.nullptr,
              ffi.nullptr,
              localRhs,
            ),
            equals(kHighsStatusOk),
          );
          expect(sRaw.modelStatus, equals(ModelStatus.infeasible));
          expect(sRaw.objectiveValue, closeTo(sWrap.objectiveValue, 1e-4));
          _expectIntegral(sRaw.solution.colValue);
        });
      });
    });

    group('quadratic programming', () {
      // Upstream call_highs_from_c.c `minimal_api_qp`:
      //   min  -x1 + 0.5 * (2*x0^2 - 2*x0*x2 + 0.2*x1^2 + 2*x2^2)
      //   s.t. x0 + x1 + x2 >= 1, x >= 0
      // Optimal: x = [0, 5, 0], obj = -2.5.
      const minQpCost = [0.0, -1.0, 0.0];
      const minQpColLower = [0.0, 0.0, 0.0];
      const minQpColUpper = [double.infinity, double.infinity, double.infinity];
      const minQpRowLower = [1.0];
      const minQpRowUpper = [double.infinity];
      const minQpDenseA = [
        [1.0, 1.0, 1.0],
      ];
      const minQpDenseQ = [
        [2.0, 0.0, -1.0],
        [0.0, 0.2, 0.0],
        [-1.0, 0.0, 2.0],
      ];
      const minQpTriQ = [
        [2.0, 0.0, 0.0],
        [0.0, 0.2, 0.0],
        [-1.0, 0.0, 2.0],
      ];

      // HiGHS applies 1e-7 diagonal regularization to QP Hessians by default
      // (e.g., 1 / (0.2 + 1e-7) = 4.9999975), so QP checks use 1e-5 tolerance.
      const qpTol = 1e-5;

      test('call_highs_from_c minimal_api_qp in square and triangular formats '
          'with raw Highs_qpCall and Highs_passModel parity', () {
        final a = Matrix.fromDense(minQpDenseA);
        final qSquare = Matrix.fromDense(minQpDenseQ);
        final qTri = Matrix.fromDense(minQpTriQ);

        // High-level default (HessianFormat.square) and triangular.
        for (final (q, format) in [
          (qSquare, HessianFormat.square),
          (qTri, HessianFormat.triangular),
        ]) {
          final highs = _createSolver();
          highs.passModel(
            colCost: minQpCost,
            colLower: minQpColLower,
            colUpper: minQpColUpper,
            rowLower: minQpRowLower,
            rowUpper: minQpRowUpper,
            a: a,
            hessian: q,
            hessianFormat: format,
          );
          expect(highs.hessianNumNz, equals(4));
          expect(highs.run(), equals(ModelStatus.optimal));
          expect(highs.objectiveValue, closeTo(-2.5, qpTol));
          final sol = highs.solution;
          _expectVectorCloseTo(sol.colValue, [0.0, 5.0, 0.0], tol: qpTol);
          _expectVectorCloseTo(sol.rowValue, [5.0], tol: qpTol);
          _expectVectorCloseTo(sol.colDual!, [0.0, 0.0, 0.0], tol: qpTol);
          _expectVectorCloseTo(sol.rowDual!, [0.0], tol: qpTol);
        }

        // Raw Highs_qpCall and Highs_passModel FFI parity.
        using((arena) {
          final colCostPtr = arena<ffi.Double>(3)
            ..asTypedList(3).setAll(0, minQpCost);
          final colLowerPtr = arena<ffi.Double>(3)
            ..asTypedList(3).setAll(0, minQpColLower);
          final colUpperPtr = arena<ffi.Double>(3)
            ..asTypedList(3).setAll(0, minQpColUpper);
          final rowLowerPtr = arena<ffi.Double>(1)
            ..asTypedList(1).setAll(0, minQpRowLower);
          final rowUpperPtr = arena<ffi.Double>(1)
            ..asTypedList(1).setAll(0, minQpRowUpper);
          final aStartPtr = arena<HighsInt>(a.start.length);
          for (var i = 0; i < a.start.length; i++) {
            aStartPtr[i] = a.start[i];
          }
          final aIndexPtr = arena<HighsInt>(a.index.length);
          for (var i = 0; i < a.index.length; i++) {
            aIndexPtr[i] = a.index[i];
          }
          final aValuePtr = arena<ffi.Double>(a.value.length)
            ..asTypedList(a.value.length).setAll(0, a.value);
          final qStartPtr = arena<HighsInt>(qTri.start.length);
          for (var i = 0; i < qTri.start.length; i++) {
            qStartPtr[i] = qTri.start[i];
          }
          final qIndexPtr = arena<HighsInt>(qTri.index.length);
          for (var i = 0; i < qTri.index.length; i++) {
            qIndexPtr[i] = qTri.index[i];
          }
          final qValuePtr = arena<ffi.Double>(qTri.value.length)
            ..asTypedList(qTri.value.length).setAll(0, qTri.value);

          final colValuePtr = arena<ffi.Double>(3);
          final colDualPtr = arena<ffi.Double>(3);
          final rowValuePtr = arena<ffi.Double>(1);
          final rowDualPtr = arena<ffi.Double>(1);
          final colBasisPtr = arena<HighsInt>(3);
          final rowBasisPtr = arena<HighsInt>(1);
          final modelStatusPtr = arena<HighsInt>();

          final qpStatus = Highs_qpCall(
            3,
            1,
            a.nnz,
            qTri.nnz,
            kHighsMatrixFormatColwise,
            kHighsHessianFormatTriangular,
            kHighsObjSenseMinimize,
            0.0,
            colCostPtr,
            colLowerPtr,
            colUpperPtr,
            rowLowerPtr,
            rowUpperPtr,
            aStartPtr,
            aIndexPtr,
            aValuePtr,
            qStartPtr,
            qIndexPtr,
            qValuePtr,
            colValuePtr,
            colDualPtr,
            rowValuePtr,
            rowDualPtr,
            colBasisPtr,
            rowBasisPtr,
            modelStatusPtr,
          );
          expect(qpStatus, equals(kHighsStatusOk));
          expect(
            ModelStatus.fromValue(modelStatusPtr.value),
            equals(ModelStatus.optimal),
          );
          _expectVectorCloseTo(colValuePtr.asTypedList(3), [
            0.0,
            5.0,
            0.0,
          ], tol: qpTol);
          _expectVectorCloseTo(rowValuePtr.asTypedList(1), [5.0], tol: qpTol);
          _expectVectorCloseTo(colDualPtr.asTypedList(3), [
            0.0,
            0.0,
            0.0,
          ], tol: qpTol);
          _expectVectorCloseTo(rowDualPtr.asTypedList(1), [0.0], tol: qpTol);

          final rawSolver = _createSolver();
          final passStatus = Highs_passModel(
            rawSolver.pointer,
            3,
            1,
            a.nnz,
            qTri.nnz,
            kHighsMatrixFormatColwise,
            kHighsHessianFormatTriangular,
            kHighsObjSenseMinimize,
            0.0,
            colCostPtr,
            colLowerPtr,
            colUpperPtr,
            rowLowerPtr,
            rowUpperPtr,
            aStartPtr,
            aIndexPtr,
            aValuePtr,
            qStartPtr,
            qIndexPtr,
            qValuePtr,
            ffi.nullptr,
          );
          expect(passStatus, equals(kHighsStatusOk));
          expect(rawSolver.hessianNumNz, equals(4));
          expect(rawSolver.run(), equals(ModelStatus.optimal));
          expect(rawSolver.objectiveValue, closeTo(-2.5, qpTol));
          _expectVectorCloseTo(rawSolver.solution.colValue, [
            0.0,
            5.0,
            0.0,
          ], tol: qpTol);
        });
      });

      test('call_highs_from_python test-semi-definite0', () {
        // min  x0 + x1 + 2*x2 + 0.5 * (2*x0^2 - 2*x0*x2 + x2^2)
        // s.t. x0 + x1 + x2 >= 2, x >= 0
        // Optimal: x = [0, 2, 0], obj = 2.0, colDual = [0, 0, 1],
        // rowDual = [1.0], hessianNumNz = 4 (includes inserted 0.0 at (1, 1)).
        final highs = _createSolver();
        highs.passModel(
          colCost: const [1.0, 1.0, 2.0],
          colLower: const [0.0, 0.0, 0.0],
          colUpper: const [double.infinity, double.infinity, double.infinity],
          rowLower: const [2.0],
          rowUpper: const [double.infinity],
          a: Matrix.fromDense(minQpDenseA),
          hessian: Matrix.fromDense(const [
            [2.0, 0.0, -1.0],
            [0.0, 0.0, 0.0],
            [-1.0, 0.0, 1.0],
          ]),
        );
        expect(highs.hessianNumNz, equals(4));
        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(2.0, _tol));

        final sol = highs.solution;
        _expectVectorCloseTo(sol.colValue, [0.0, 2.0, 0.0]);
        _expectVectorCloseTo(sol.rowValue, [2.0]);
        _expectVectorCloseTo(sol.colDual!, [0.0, 0.0, 1.0]);
        _expectVectorCloseTo(sol.rowDual!, [1.0]);
      });

      test('QP KKT stationarity and complementary slackness invariants', () {
        final cases =
            <
              ({
                String name,
                List<double> colCost,
                List<double> colLower,
                List<double> colUpper,
                List<double> rowLower,
                List<double> rowUpper,
                List<List<double>> denseA,
                List<List<double>> denseQ,
                ObjectiveSense sense,
                double offset,
                double expectedObj,
                List<double> expectedX,
              })
            >[
              (
                name: 'minimal_api_qp',
                colCost: minQpCost,
                colLower: minQpColLower,
                colUpper: minQpColUpper,
                rowLower: minQpRowLower,
                rowUpper: minQpRowUpper,
                denseA: minQpDenseA,
                denseQ: minQpDenseQ,
                sense: ObjectiveSense.minimize,
                offset: 0.0,
                expectedObj: -2.5,
                expectedX: [0.0, 5.0, 0.0],
              ),
              (
                name: 'test-semi-definite0',
                colCost: [1.0, 1.0, 2.0],
                colLower: [0.0, 0.0, 0.0],
                colUpper: [double.infinity, double.infinity, double.infinity],
                rowLower: [2.0],
                rowUpper: [double.infinity],
                denseA: minQpDenseA,
                denseQ: [
                  [2.0, 0.0, -1.0],
                  [0.0, 0.0, 0.0],
                  [-1.0, 0.0, 1.0],
                ],
                sense: ObjectiveSense.minimize,
                offset: 0.0,
                expectedObj: 2.0,
                expectedX: [0.0, 2.0, 0.0],
              ),
              (
                name: 'equality-constrained coupled QP',
                // min 0.5*(4*x0^2 + 2*x0*x1 + 2*x1^2) + x0 + x1
                // s.t. x0 + x1 == 1, x >= 0 -> x = [0.25, 0.75], obj = 1.875.
                colCost: [1.0, 1.0],
                colLower: [0.0, 0.0],
                colUpper: [double.infinity, double.infinity],
                rowLower: [1.0],
                rowUpper: [1.0],
                denseA: [
                  [1.0, 1.0],
                ],
                denseQ: [
                  [4.0, 1.0],
                  [1.0, 2.0],
                ],
                sense: ObjectiveSense.minimize,
                offset: 0.0,
                expectedObj: 1.875,
                expectedX: [0.25, 0.75],
              ),
              (
                name: 'concave maximize QP with offset',
                colCost: [4.0, 5.0],
                colLower: [0.0, 0.0],
                colUpper: [double.infinity, double.infinity],
                rowLower: [4.0],
                rowUpper: [double.infinity],
                denseA: [
                  [1.0, 1.0],
                ],
                denseQ: [
                  [-2.0, -1.0],
                  [-1.0, -2.0],
                ],
                sense: ObjectiveSense.maximize,
                offset: 10.0,
                expectedObj: 16.25,
                expectedX: [1.5, 2.5],
              ),
            ];

        for (final c in cases) {
          final highs = _createSolver();
          highs.passModel(
            colCost: c.colCost,
            colLower: c.colLower,
            colUpper: c.colUpper,
            rowLower: c.rowLower,
            rowUpper: c.rowUpper,
            a: Matrix.fromDense(c.denseA),
            hessian: Matrix.fromDense(c.denseQ),
            sense: c.sense,
            offset: c.offset,
          );
          expect(highs.run(), equals(ModelStatus.optimal), reason: c.name);
          expect(highs.objectiveValue, closeTo(c.expectedObj, qpTol));
          final sol = highs.solution;
          _expectVectorCloseTo(sol.colValue, c.expectedX, tol: qpTol);
          _expectQpKktInvariants(
            colCost: c.colCost,
            colLower: c.colLower,
            colUpper: c.colUpper,
            rowLower: c.rowLower,
            rowUpper: c.rowUpper,
            denseA: c.denseA,
            denseQ: c.denseQ,
            sense: c.sense,
            offset: c.offset,
            objectiveValue: highs.objectiveValue,
            sol: sol,
          );
        }
      });
    });

    group('multi-objective optimization', () {
      double dot(List<double> a, List<double> b) {
        var sum = 0.0;
        for (var i = 0; i < a.length; i++) {
          sum += a[i] * b[i];
        }
        return sum;
      }

      group('upstream multiple_objective.py 2-var LP', () {
        Solver createMultipleObjectiveLp() {
          // x0, x1 >= 0; 3*x0 + x1 <= 18; x0 + x1 <= 8; x0 + 2*x1 <= 14.
          final highs = _createSolver();
          highs.passLp(
            colCost: const [0.0, 0.0],
            colLower: const [0.0, 0.0],
            colUpper: const [double.infinity, double.infinity],
            rowLower: const [
              -double.infinity,
              -double.infinity,
              -double.infinity,
            ],
            rowUpper: const [18.0, 8.0, 14.0],
            a: Matrix.fromDense(const [
              [3.0, 1.0],
              [1.0, 1.0],
              [1.0, 2.0],
            ]),
          );
          return highs;
        }

        test('Case 1: blended mode', () {
          final highs = createMultipleObjectiveLp();
          highs.options.blendMultiObjectives = true;
          highs.passLinearObjectives([
            LinearObjective(
              weight: -1.0,
              offset: -1.0,
              coefficients: const [1.0, 1.0],
              absTolerance: 0.0,
              relTolerance: 0.0,
              priority: 10,
            ),
            LinearObjective(
              weight: 1e-4,
              offset: 0.0,
              coefficients: const [1.0, 0.0],
              absTolerance: 0.0,
              relTolerance: 0.0,
              priority: 0,
            ),
          ]);

          expect(highs.run(), equals(ModelStatus.optimal));
          expect(highs.objectiveValue, closeTo(-6.9998, 1e-9));
          final sol = highs.solution;
          _expectVectorCloseTo(sol.colValue, [2.0, 6.0], tol: 1e-9);
          _expectVectorCloseTo(sol.rowValue, [12.0, 8.0, 14.0], tol: 1e-9);
          expect(sol.colDual, isNotNull);
          expect(sol.rowDual, isNotNull);
        });

        test('Case 2: lexicographic mode with absTolerance binding', () {
          final highs = createMultipleObjectiveLp();
          highs.options.blendMultiObjectives = false;
          highs.passLinearObjectives([
            LinearObjective(
              weight: -1.0,
              offset: -1.0,
              coefficients: const [1.0001, 1.0],
              absTolerance: 1e-5,
              relTolerance: 0.05,
              priority: 10,
            ),
            LinearObjective(
              weight: 1e-3,
              offset: 0.0,
              coefficients: const [1.0, 0.0],
              absTolerance: 0.0,
              relTolerance: 0.0,
              priority: 0,
            ),
          ]);

          expect(highs.run(), equals(ModelStatus.optimal));
          expect(highs.objectiveValue, equals(0.0));
          final sol = highs.solution;
          _expectVectorCloseTo(sol.colValue, [4.9, 3.1]);
          _expectVectorCloseTo(sol.rowValue, [17.8, 8.0, 11.1]);
          expect(sol.colDual, isNull);
          expect(sol.rowDual, isNull);
        });

        test('Case 3: lexicographic mode with relTolerance binding', () {
          final highs = createMultipleObjectiveLp();
          highs.options.blendMultiObjectives = false;
          highs.passLinearObjectives([
            LinearObjective(
              weight: -1.0,
              offset: -1.0,
              coefficients: const [1.0001, 1.0],
              relTolerance: 0.05,
              priority: 10,
            ),
            LinearObjective(
              weight: 1e-3,
              offset: 0.0,
              coefficients: const [1.0, 0.0],
              absTolerance: 0.0,
              relTolerance: 0.0,
              priority: 0,
            ),
          ]);

          expect(highs.run(), equals(ModelStatus.optimal));
          expect(highs.objectiveValue, equals(0.0));
          final sol = highs.solution;
          _expectVectorCloseTo(sol.colValue, [1.3006898620, 6.3496550690]);
          expect(0.5001 * sol.colValue[0], closeTo(0.650475, _tol));
          expect(sol.colValue[0] + 2.0 * sol.colValue[1], closeTo(14.0, _tol));
          expect(sol.rowValue, hasLength(3));
          expect(sol.colDual, isNull);
          expect(sol.rowDual, isNull);
        });
      });

      group('upstream multi_objective.py 20-var binary MIP', () {
        const profit = [
          [
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
          ],
          [
            1.0,
            1.0,
            0.0,
            0.0,
            1.0,
            1.0,
            0.0,
            0.0,
            1.0,
            1.0,
            0.0,
            0.0,
            1.0,
            1.0,
            0.0,
            0.0,
            1.0,
            1.0,
            0.0,
            0.0,
          ],
          [
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0,
            0.0,
            1.0,
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
            0.0,
          ],
          [
            1.0,
            1.0,
            1.0,
            1.0,
            0.0,
            1.0,
            0.0,
            0.0,
            1.0,
            1.0,
            0.0,
            0.0,
            0.0,
            1.0,
            1.0,
            1.0,
            0.0,
            0.0,
            0.0,
            0.0,
          ],
        ];

        Solver createBinaryKnapsackMip() {
          final highs = _createSolver();
          highs.passMip(
            colCost: List.filled(20, 0.0),
            colLower: List.filled(20, 0.0),
            colUpper: List.filled(20, 1.0),
            rowLower: const [-double.infinity],
            rowUpper: const [13.0],
            a: Matrix.fromDense([List.filled(20, 1.0)]),
            integrality: List.filled(20, VariableType.integer),
          );
          return highs;
        }

        test('lexicographic mode', () {
          final highs = createBinaryKnapsackMip();
          highs.options.blendMultiObjectives = false;
          highs.passLinearObjectives([
            for (var k = 0; k < profit.length; k++)
              LinearObjective(
                weight: -1.0,
                offset: 0.0,
                coefficients: profit[k],
                absTolerance: 0.01,
                relTolerance: 0.001,
                priority: -k,
              ),
          ]);

          expect(highs.run(), equals(ModelStatus.optimal));
          expect(highs.objectiveValue, equals(0.0));
          final sol = highs.solution;
          _expectIntegral(sol.colValue);
          final sumX = sol.colValue.reduce((a, b) => a + b);
          expect(sumX, lessThanOrEqualTo(13.0 + _tol));
          expect(sol.rowValue, hasLength(1));
          expect(sol.rowValue[0], closeTo(sumX, _tol));
          expect(sol.colDual, isNull);
          expect(sol.rowDual, isNull);

          final objValues = [
            for (final coeffs in profit) dot(coeffs, sol.colValue),
          ];
          _expectVectorCloseTo(objValues, [10.0, 7.0, 4.0, 6.0]);
        });

        test('blended mode', () {
          final highs = createBinaryKnapsackMip();
          highs.options.blendMultiObjectives = true;
          highs.passLinearObjectives([
            for (var k = 0; k < profit.length; k++)
              LinearObjective(
                weight: -1.0 / (k + 1),
                offset: 0.0,
                coefficients: profit[k],
                absTolerance: 0.0,
                relTolerance: 0.0,
                priority: 0,
              ),
          ]);

          expect(highs.run(), equals(ModelStatus.optimal));
          expect(highs.objectiveValue, closeTo(-197.0 / 12.0, _tol));
          final sol = highs.solution;
          _expectIntegral(sol.colValue);
          final sumX = sol.colValue.reduce((a, b) => a + b);
          expect(sumX, lessThanOrEqualTo(13.0 + _tol));
          expect(sol.rowValue, hasLength(1));
          expect(sol.rowValue[0], closeTo(sumX, _tol));
          expect(sol.colDual, isNull);
          expect(sol.rowDual, isNull);

          final objValues = [
            for (final coeffs in profit) dot(coeffs, sol.colValue),
          ];
          _expectVectorCloseTo(objValues, [9.0, 8.0, 5.0, 7.0]);
        });
      });

      test(
        'raw FFI Highs_passLinearObjectives / Highs_addLinearObjective parity',
        () {
          Solver createBaseLp() {
            final s = _createSolver();
            s.passLp(
              colCost: const [0.0, 0.0],
              colLower: const [0.0, 0.0],
              colUpper: const [double.infinity, double.infinity],
              rowLower: const [
                -double.infinity,
                -double.infinity,
                -double.infinity,
              ],
              rowUpper: const [18.0, 8.0, 14.0],
              a: Matrix.fromDense(const [
                [3.0, 1.0],
                [1.0, 1.0],
                [1.0, 2.0],
              ]),
            );
            return s;
          }

          final objectives = [
            LinearObjective(
              weight: -1.0,
              offset: -1.0,
              coefficients: const [1.0001, 1.0],
              absTolerance: 1e-5,
              relTolerance: 0.05,
              priority: 10,
            ),
            LinearObjective(
              weight: 1e-3,
              offset: 0.0,
              coefficients: const [1.0, 0.0],
              absTolerance: 0.0,
              relTolerance: 0.0,
              priority: 0,
            ),
          ];

          for (final blend in [true, false]) {
            // High-level via passLinearObjectives.
            final wrappedPass = createBaseLp();
            wrappedPass.options.blendMultiObjectives = blend;
            wrappedPass.passLinearObjectives(objectives);
            expect(wrappedPass.run(), equals(ModelStatus.optimal));

            // High-level via addLinearObjective.
            final wrappedAdd = createBaseLp();
            wrappedAdd.options.blendMultiObjectives = blend;
            for (final obj in objectives) {
              wrappedAdd.addLinearObjective(obj);
            }
            expect(wrappedAdd.run(), equals(ModelStatus.optimal));

            // Raw FFI via Highs_passLinearObjectives and
            // Highs_addLinearObjective.
            using((arena) {
              final rawPass = createBaseLp();
              rawPass.options.blendMultiObjectives = blend;
              final count = objectives.length;
              final weightsPtr = arena<ffi.Double>(count);
              final offsetsPtr = arena<ffi.Double>(count);
              final coeffsPtr = arena<ffi.Double>(count * 2);
              final absTolPtr = arena<ffi.Double>(count);
              final relTolPtr = arena<ffi.Double>(count);
              final prioritiesPtr = arena<HighsInt>(count);
              for (var i = 0; i < count; i++) {
                final o = objectives[i];
                weightsPtr[i] = o.weight;
                offsetsPtr[i] = o.offset;
                coeffsPtr[i * 2] = o.coefficients[0];
                coeffsPtr[i * 2 + 1] = o.coefficients[1];
                absTolPtr[i] = o.absTolerance ?? -1.0;
                relTolPtr[i] = o.relTolerance ?? -1.0;
                prioritiesPtr[i] = o.priority;
              }
              expect(
                Highs_passLinearObjectives(
                  rawPass.pointer,
                  count,
                  weightsPtr,
                  offsetsPtr,
                  coeffsPtr,
                  absTolPtr,
                  relTolPtr,
                  prioritiesPtr,
                ),
                equals(kHighsStatusOk),
              );
              expect(Highs_run(rawPass.pointer), equals(kHighsStatusOk));

              final rawAdd = createBaseLp();
              rawAdd.options.blendMultiObjectives = blend;
              for (final o in objectives) {
                final cPtr = arena<ffi.Double>(2)
                  ..asTypedList(2).setAll(0, o.coefficients);
                expect(
                  Highs_addLinearObjective(
                    rawAdd.pointer,
                    o.weight,
                    o.offset,
                    cPtr,
                    o.absTolerance ?? -1.0,
                    o.relTolerance ?? -1.0,
                    o.priority,
                  ),
                  equals(kHighsStatusOk),
                );
              }
              expect(Highs_run(rawAdd.pointer), equals(kHighsStatusOk));

              final passColVal = arena<ffi.Double>(2);
              final passRowVal = arena<ffi.Double>(3 + (blend ? 0 : count - 1));
              expect(
                Highs_getSolution(
                  rawPass.pointer,
                  passColVal,
                  ffi.nullptr,
                  passRowVal,
                  ffi.nullptr,
                ),
                equals(kHighsStatusOk),
              );
              final addColVal = arena<ffi.Double>(2);
              final addRowVal = arena<ffi.Double>(3 + (blend ? 0 : count - 1));
              expect(
                Highs_getSolution(
                  rawAdd.pointer,
                  addColVal,
                  ffi.nullptr,
                  addRowVal,
                  ffi.nullptr,
                ),
                equals(kHighsStatusOk),
              );

              final wrappedPassSol = wrappedPass.solution;
              final wrappedAddSol = wrappedAdd.solution;
              expect(
                wrappedPass.objectiveValue,
                closeTo(Highs_getObjectiveValue(rawPass.pointer), 1e-9),
              );
              expect(
                wrappedAdd.objectiveValue,
                closeTo(Highs_getObjectiveValue(rawAdd.pointer), 1e-9),
              );
              _expectVectorCloseTo(
                wrappedPassSol.colValue,
                passColVal.asTypedList(2),
                tol: 1e-9,
              );
              _expectVectorCloseTo(
                wrappedAddSol.colValue,
                addColVal.asTypedList(2),
                tol: 1e-9,
              );
              _expectVectorCloseTo(
                wrappedPassSol.rowValue,
                passRowVal.asTypedList(3),
                tol: 1e-9,
              );
              _expectVectorCloseTo(
                wrappedAddSol.rowValue,
                addRowVal.asTypedList(3),
                tol: 1e-9,
              );
            });
          }
        },
      );
    });

    group('CsrMatrixBuilder and CscMatrixBuilder', () {
      test('CsrMatrixBuilder with passLp and addRows', () {
        final highs = _createSolver();

        final baseBuilder = CsrMatrixBuilder(cols: 2);
        baseBuilder.addEntry(1, 1.0);
        baseBuilder.endRow();
        baseBuilder.addRow([0, 1], [1.0, 2.0]);

        highs.passLp(
          colCost: _canonicalColCost,
          colLower: _canonicalColLower,
          colUpper: _canonicalColUpper,
          rowLower: [_canonicalRowLower[0], _canonicalRowLower[1]],
          rowUpper: [_canonicalRowUpper[0], _canonicalRowUpper[1]],
          a: baseBuilder.build(),
          offset: _canonicalOffset,
        );

        final extraRowBuilder = CsrMatrixBuilder(cols: 2);
        extraRowBuilder.addEntry(0, 3.0);
        extraRowBuilder.addEntry(1, 2.0);
        extraRowBuilder.endRow();
        highs.addRows(
          lower: [_canonicalRowLower[2]],
          upper: [_canonicalRowUpper[2]],
          a: extraRowBuilder.build(),
        );

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(5.75, _tol));
        final sol = highs.solution;
        _expectVectorCloseTo(sol.colValue, [0.5, 2.25]);
        _expectVectorCloseTo(sol.rowValue, [2.25, 5.0, 6.0]);
      });

      test('CscMatrixBuilder with addCols and passHessian', () {
        final highs = _createSolver();
        // Minimize x0^2 + x1^2 - 2*x0 - 4*x1 s.t. x0 + x1 >= 4, x0, x1 >= 0.
        // Unique optimum: x = (1.5, 2.5), objective = -4.5.
        highs.addRows(lower: [4.0], upper: [double.infinity]);

        final colBuilder = CscMatrixBuilder(rows: 1);
        colBuilder.addEntry(0, 1.0);
        colBuilder.endCol();
        colBuilder.addCol([0], [1.0]);

        highs.addCols(
          cost: [-2.0, -4.0],
          lower: [0.0, 0.0],
          upper: [double.infinity, double.infinity],
          a: colBuilder.build(),
        );

        final hessianBuilder = CscMatrixBuilder(rows: 2);
        hessianBuilder.addEntry(0, 2.0);
        hessianBuilder.endCol();
        hessianBuilder.addCol([1], [2.0]);
        highs.passHessian(hessianBuilder.build());

        expect(highs.run(), equals(ModelStatus.optimal));
        expect(highs.objectiveValue, closeTo(-4.5, _tol));
        final sol = highs.solution;
        _expectVectorCloseTo(sol.colValue, [1.5, 2.5]);
        _expectVectorCloseTo(sol.rowValue, [4.0]);
      });
    });
  });
}
