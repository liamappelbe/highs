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
  // Infeasible LP with two redundant slack constraints and two conflicting
  // constraints:
  //
  // Minimize:
  //   x_0 + 2 x_1
  //
  // Subject to:
  //   r0 (slack_sum):   x_0 + x_1 <= 100
  //   r1 (min_demand):  x_0 + x_1 >= 6
  //   r2 (max_supply):  x_0 + x_1 <= 2
  //   r3 (slack_diff):  x_0 - x_1 <= 50
  //   0 <= x_0, x_1 <= 10
  final solver = Solver();
  try {
    solver.options.outputFlag = false;
    solver.options.iisStrategy = kHighsIisStrategyFromLpRowPriority;

    solver.passLp(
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
    solver.setColName(0, 'x_0');
    solver.setColName(1, 'x_1');
    solver.setRowName(0, 'slack_sum');
    solver.setRowName(1, 'min_demand');
    solver.setRowName(2, 'max_supply');
    solver.setRowName(3, 'slack_diff');

    final status = solver.run();
    print('Initial solve status: $status');

    if (status == ModelStatus.infeasible) {
      // Compute an Irreducible Inconsistent Subsystem (IIS) to pinpoint the
      // minimal conflicting subset of columns and rows.
      final iis = solver.getIis();
      print('');
      print('Irreducible Inconsistent Subsystem (IIS):');
      print('  Conflicting columns:');
      for (var i = 0; i < iis.colIndex.length; i++) {
        final col = iis.colIndex[i];
        print('    ${solver.getColName(col)}: bound=${iis.colBound[i].name}');
      }
      print('  Conflicting rows:');
      for (var i = 0; i < iis.rowIndex.length; i++) {
        final row = iis.rowIndex[i];
        print('    ${solver.getRowName(row)}: bound=${iis.rowBound[i].name}');
      }

      // Compute a minimum-violation relaxation of the constraint right-hand
      // sides (unit penalty per unit of violation).
      solver.feasibilityRelaxation(globalRhsPenalty: 1.0);
      final relaxed = solver.solution;
      print('');
      print('Feasibility relaxation (globalRhsPenalty: 1.0):');
      print(
        '  Minimum total violation: ${solver.objectiveValue.toStringAsFixed(4)}',
      );
      print('  Relaxed primal solution:');
      for (var i = 0; i < relaxed.colValue.length; i++) {
        print(
          '    ${solver.getColName(i)} = '
          '${relaxed.colValue[i].toStringAsFixed(4)}',
        );
      }
      print('  Relaxed row activities:');
      for (var i = 0; i < relaxed.rowValue.length; i++) {
        print(
          '    ${solver.getRowName(i)} = '
          '${relaxed.rowValue[i].toStringAsFixed(4)}',
        );
      }
    }
  } finally {
    solver.dispose();
  }
}
