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
  // Incremental model construction, in-place modification, and basis
  // warm-starting using the upstream HiGHS distillation LP:
  //
  // Minimize:
  //   8 x_0 + 10 x_1
  //
  // Subject to:
  //   2 x_0 + 2 x_1 >= 7   (gasoline)
  //   3 x_0 + 4 x_1 >= 12  (kerosene)
  //   2 x_0 +   x_1 >= 6   (fuel_oil)
  //   x_0, x_1 >= 0
  //
  // Optimal solution:
  //   x* = [2.4, 1.2], obj* = 31.2
  final solver = _buildDistillationLp();
  try {
    final status = solver.run();
    final sol = solver.solution;
    print('Initial LP solve: $status');
    print('  Objective: ${solver.objectiveValue.toStringAsFixed(4)}');
    print('  Solution:  ${_formatSolution(solver, sol.colValue)}');
    print('  Simplex iterations: ${solver.info.simplexIterationCount}');

    // Save the optimal basis before modifying the model.
    final optimalBasis = solver.basis;

    // Modify the model in place: raise x_0's cost, tighten x_1's lower bound,
    // and add a blending cap x_0 + x_1 <= 4.
    solver.changeColCost(0, 9.0);
    solver.changeColBounds(1, lower: 1.5, upper: double.infinity);
    final capRow = solver.addRow(
      upper: 4.0,
      indices: [0, 1],
      values: [1.0, 1.0],
    );
    solver.setRowName(capRow, 'total_cap');

    final modStatus = solver.run();
    final modSol = solver.solution;
    print('');
    print('After in-place edits (cost, bound, new row): $modStatus');
    print('  Objective: ${solver.objectiveValue.toStringAsFixed(4)}');
    print('  Solution:  ${_formatSolution(solver, modSol.colValue)}');
    print('  Simplex iterations: ${solver.info.simplexIterationCount}');

    // Warm-start a fresh solver instance with the saved basis.
    final warmSolver = _buildDistillationLp();
    try {
      warmSolver.basis = optimalBasis;
      final warmStatus = warmSolver.run();
      final warmSol = warmSolver.solution;
      print('');
      print('Fresh solver warm-started with saved basis: $warmStatus');
      print('  Objective: ${warmSolver.objectiveValue.toStringAsFixed(4)}');
      print('  Solution:  ${_formatSolution(warmSolver, warmSol.colValue)}');
      print('  Simplex iterations: ${warmSolver.info.simplexIterationCount}');
    } finally {
      warmSolver.dispose();
    }
  } finally {
    solver.dispose();
  }
}

Solver _buildDistillationLp() {
  final solver = Solver();
  solver.options.outputFlag = false;

  solver.addVars(lower: [0.0, 0.0], upper: [double.infinity, double.infinity]);
  solver.changeColCost(0, 8.0);
  solver.changeColCost(1, 10.0);
  solver.setColName(0, 'crude_a');
  solver.setColName(1, 'crude_b');

  solver.addRows(
    lower: [7.0, 12.0, 6.0],
    upper: [double.infinity, double.infinity, double.infinity],
    a: Matrix.fromDense([
      [2.0, 2.0],
      [3.0, 4.0],
      [2.0, 1.0],
    ], format: MatrixFormat.rowwise),
  );
  solver.setRowName(0, 'gasoline');
  solver.setRowName(1, 'kerosene');
  solver.setRowName(2, 'fuel_oil');
  return solver;
}

String _formatSolution(Solver solver, List<double> values) => [
  for (var i = 0; i < values.length; i++)
    '${solver.getColName(i)}=${values[i].toStringAsFixed(4)}',
].join(', ');
