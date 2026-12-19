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

void main() {
  print('HiGHS version: ${Solver.version}');
  print('');

  _solveLp();
  print('');
  _solveMip();
}

void _solveLp() {
  // Minimize:
  //   x_0 + x_1 + 3
  //
  // Subject to:
  //        x_1 <= 7
  //   5 <= x_0 + 2 x_1 <= 15
  //   6 <= 3 x_0 + 2 x_1
  //   0 <= x_0 <= 4, 1 <= x_1
  //
  // Optimal solution:
  //   x* = [0.5, 2.25], obj* = 5.75
  final solver = Solver();
  try {
    solver.options.outputFlag = false;

    solver.passLp(
      colCost: [1.0, 1.0],
      colLower: [0.0, 1.0],
      colUpper: [4.0, double.infinity],
      rowLower: [-double.infinity, 5.0, 6.0],
      rowUpper: [7.0, 15.0, double.infinity],
      a: Matrix.fromDense([
        [0.0, 1.0],
        [1.0, 2.0],
        [3.0, 2.0],
      ]),
      sense: ObjectiveSense.minimize,
      offset: 3.0,
    );

    final status = solver.run();
    final solution = solver.solution;

    print('LP status: $status');
    print('Objective value: ${solver.objectiveValue.toStringAsFixed(4)}');
    print('Simplex iterations: ${solver.info.simplexIterationCount}');
    print('Primal solution:');
    for (var i = 0; i < solution.colValue.length; i++) {
      print('  x[$i] = ${solution.colValue[i].toStringAsFixed(4)}');
    }
    print('Row duals:');
    final rowDual = solution.rowDual!;
    for (var i = 0; i < rowDual.length; i++) {
      print('  y[$i] = ${rowDual[i].toStringAsFixed(4)}');
    }
  } finally {
    solver.dispose();
  }
}

void _solveMip() {
  // Maximize:
  //   5 x_0 + 4 x_1
  //
  // Subject to:
  //   x_0 + x_1 <= 5
  //   10 x_0 + 6 x_1 <= 45
  //   x_0, x_1 >= 0, integer
  //
  // Optimal solution:
  //   x* = [3, 2], obj* = 23
  final solver = Solver();
  try {
    solver.options.outputFlag = false;

    solver.passMip(
      colCost: [5.0, 4.0],
      colLower: [0.0, 0.0],
      colUpper: [double.infinity, double.infinity],
      rowLower: [-double.infinity, -double.infinity],
      rowUpper: [5.0, 45.0],
      a: Matrix.fromTriplets(2, 2, [
        (0, 0, 1.0),
        (0, 1, 1.0),
        (1, 0, 10.0),
        (1, 1, 6.0),
      ]),
      integrality: [VariableType.integer, VariableType.integer],
      sense: ObjectiveSense.maximize,
    );

    final status = solver.run();
    final solution = solver.solution;

    print('MIP status: $status');
    print('Objective value: ${solver.objectiveValue.toStringAsFixed(4)}');
    print('MIP node count: ${solver.info.mipNodeCount}');
    print('MIP gap: ${solver.info.mipGap.toStringAsFixed(4)}');
    print('Primal solution:');
    for (var i = 0; i < solution.colValue.length; i++) {
      print('  x[$i] = ${solution.colValue[i].toStringAsFixed(4)}');
    }
  } finally {
    solver.dispose();
  }
}
