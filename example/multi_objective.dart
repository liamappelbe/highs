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
  // Multi-objective linear program (upstream HiGHS `multiple_objective.py`):
  //
  // Feasible region:
  //   3 x_0 +   x_1 <= 18
  //     x_0 +   x_1 <= 8
  //     x_0 + 2 x_1 <= 14
  //   x_0, x_1 >= 0
  //
  // Demonstrates blended (weighted-sum) vs. lexicographic (hierarchical)
  // optimization with absolute and relative degradation tolerances.
  _solveBlended();
  print('');
  _solveLexicographic(
    label: 'Lexicographic (absTolerance: 1e-5, relTolerance: 0.05)',
    absTolerance: 1e-5,
    relTolerance: 0.05,
  );
  print('');
  _solveLexicographic(
    label: 'Lexicographic (relTolerance: 0.05 only)',
    absTolerance: null,
    relTolerance: 0.05,
  );
}

Solver _createBaseLp() {
  final solver = Solver();
  solver.options.outputFlag = false;
  solver.passLp(
    colCost: [0.0, 0.0],
    colLower: [0.0, 0.0],
    colUpper: [double.infinity, double.infinity],
    rowLower: [-double.infinity, -double.infinity, -double.infinity],
    rowUpper: [18.0, 8.0, 14.0],
    a: Matrix.fromDense([
      [3.0, 1.0],
      [1.0, 1.0],
      [1.0, 2.0],
    ]),
  );
  return solver;
}

void _solveBlended() {
  final solver = _createBaseLp();
  try {
    solver.options.blendMultiObjectives = true;

    final objectives = [
      LinearObjective(
        weight: -1.0,
        offset: -1.0,
        coefficients: [1.0, 1.0],
        priority: 10,
      ),
      LinearObjective(
        weight: 1e-4,
        offset: 0.0,
        coefficients: [1.0, 0.0],
        priority: 0,
      ),
    ];
    solver.passLinearObjectives(objectives);

    final status = solver.run();
    final x = solver.solution.colValue;
    print('Blended multi-objective ($status):');
    print('  Blended objective: ${solver.objectiveValue.toStringAsFixed(4)}');
    _printSolutionAndObjectives(x, objectives);
  } finally {
    solver.dispose();
  }
}

void _solveLexicographic({
  required String label,
  required double? absTolerance,
  required double? relTolerance,
}) {
  final solver = _createBaseLp();
  try {
    solver.options.blendMultiObjectives = false;

    final objectives = [
      LinearObjective(
        weight: -1.0,
        offset: -1.0,
        coefficients: [1.0001, 1.0],
        absTolerance: absTolerance,
        relTolerance: relTolerance,
        priority: 10,
      ),
      LinearObjective(
        weight: 1e-3,
        offset: 0.0,
        coefficients: [1.0, 0.0],
        priority: 0,
      ),
    ];
    solver.passLinearObjectives(objectives);

    final status = solver.run();
    final x = solver.solution.colValue;
    print('$label ($status):');
    _printSolutionAndObjectives(x, objectives);
  } finally {
    solver.dispose();
  }
}

void _printSolutionAndObjectives(
  List<double> x,
  List<LinearObjective> objectives,
) {
  print('  x = [${x.map((v) => v.toStringAsFixed(4)).join(', ')}]');
  for (var i = 0; i < objectives.length; i++) {
    final obj = objectives[i];
    var value = obj.offset;
    for (var j = 0; j < x.length; j++) {
      value += obj.coefficients[j] * x[j];
    }
    print(
      '  Objective $i (priority ${obj.priority}, weight ${obj.weight}): '
      '${value.toStringAsFixed(4)}',
    );
  }
}
