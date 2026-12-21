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
  // Convex quadratic program (based on upstream HiGHS `minimal_api_qp`):
  //
  // Minimize:
  //   -x_1 + 1/2 (2 x_0^2 - 2 x_0 x_2 + 0.2 x_1^2 + 2 x_2^2)
  //
  // Subject to:
  //   x_0 + x_1 + x_2 >= 1
  //   0 <= x_0, x_1, x_2 <= 10
  //
  // QP optimal solution:
  //   x* = [0, 5, 0], obj* = -2.5
  final solver = Solver();
  try {
    solver.options.outputFlag = false;

    final a = Matrix.fromDense([
      [1.0, 1.0, 1.0],
    ]);

    // Symmetric positive-definite Hessian Q in sparse triplet form.
    final q = Matrix.fromTriplets(3, 3, [
      (0, 0, 2.0),
      (0, 2, -1.0),
      (1, 1, 0.2),
      (2, 0, -1.0),
      (2, 2, 2.0),
    ]);

    solver.passModel(
      colCost: [0.0, -1.0, 0.0],
      colLower: [0.0, 0.0, 0.0],
      colUpper: [10.0, 10.0, 10.0],
      rowLower: [1.0],
      rowUpper: [double.infinity],
      a: a,
      hessian: q,
    );

    final qpStatus = solver.run();
    final qpSolution = solver.solution;

    print('QP status: $qpStatus');
    print('Hessian nonzeros: ${solver.hessianNumNz}');
    print('Objective value: ${solver.objectiveValue.toStringAsFixed(4)}');
    print('Primal solution:');
    for (var i = 0; i < qpSolution.colValue.length; i++) {
      print('  x[$i] = ${qpSolution.colValue[i].toStringAsFixed(4)}');
    }

    // Clear the quadratic Hessian and re-solve the underlying linear program:
    //   Minimize -x_1 subject to x_0 + x_1 + x_2 >= 1, 0 <= x_i <= 10.
    // LP optimal solution:
    //   x_1* = 10 (with any x_0, x_2 in [0, 10]), obj* = -10.0
    print('');
    solver.clearHessian();

    final lpStatus = solver.run();
    final lpSolution = solver.solution;

    print('After clearHessian() (LP):');
    print('LP status: $lpStatus');
    print('Hessian nonzeros: ${solver.hessianNumNz}');
    print('Objective value: ${solver.objectiveValue.toStringAsFixed(4)}');
    print('Primal solution:');
    for (var i = 0; i < lpSolution.colValue.length; i++) {
      print('  x[$i] = ${lpSolution.colValue[i].toStringAsFixed(4)}');
    }
  } finally {
    solver.dispose();
  }
}
