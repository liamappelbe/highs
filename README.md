# package:highs

[![pub package](https://img.shields.io/pub/v/highs.svg)](https://pub.dev/packages/highs)
[![Build Status](https://github.com/liamappelbe/highs/workflows/CI/badge.svg)](https://github.com/liamappelbe/highs/actions?query=workflow%3ACI+branch%3Amain)

Dart bindings for the [HiGHS](https://highs.dev/) optimization solver.

HiGHS is a high-performance open-source solver for linear programming (LP),
mixed-integer linear programming (MIP), and convex quadratic programming (QP).

## Features

- **High-level Dart API**: Idiomatic wrappers around the HiGHS C API, including
  `Solver`, `Matrix`, `Solution`, `Basis`, `Iis`, `LinearObjective`, and typed
  `Options` / `AdvancedOptions` / `Info` accessors.
- **Full Modeling & Solve Workflow**:
  - One-shot LP, MIP, and convex QP loading (`passLp`, `passMip`, `passModel`,
    `passHessian`), plus incremental building and in-place editing (`addVar`,
    `addVars`, `addCol`, `addCols`, `addRow`, `addRows`, `changeColCost`,
    `changeColBounds`, `changeRowBounds`, `changeCoeff`,
    `changeColIntegrality`, `deleteCols`, `deleteRows`).
  - Warm-starting via `solver.basis = ...`, `solver.solution = ...`,
    `setLogicalBasis()`, and `setSparseSolution(...)`.
  - Model and solution file I/O (`readModel`, `writeModel`, `writeSolution`,
    `writeSolutionPretty`) with column/row/model naming.
  - Infeasibility analysis (`getIis`) and feasibility relaxation
    (`feasibilityRelaxation`).
  - Multi-objective optimization (blended and lexicographic) via
    `LinearObjective`, `addLinearObjective`, and `passLinearObjectives`.
- **Automatic Memory Management**: Native instances are freed automatically via
  `NativeFinalizer`, and can also be released eagerly with `dispose()`.
- **Prebuilt Cross-Platform Binaries**: Bundled native libraries via Dart build
  hooks for Linux, Android, macOS, iOS, and Windows, with automatic CMake
  fallback.
- **Raw FFI Access**: All generated `Highs_*` C API bindings are exported for
  callbacks and other lower-level C functions via `solver.pointer`.

## Usage

### Linear Programming (LP)

```dart
import 'package:highs/highs.dart';

void main() {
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
    if (status == ModelStatus.optimal) {
      print('Objective: ${solver.objectiveValue}');
      print('Solution: ${solver.solution.colValue}');
      print('Iterations: ${solver.info.simplexIterationCount}');
    }
  } finally {
    solver.dispose();
  }
}
```

### Mixed-Integer Programming (MIP)

```dart
import 'package:highs/highs.dart';

void main() {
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
    if (status == ModelStatus.optimal) {
      print('Objective: ${solver.objectiveValue}');
      print('Solution: ${solver.solution.colValue}');
      print('MIP nodes: ${solver.info.mipNodeCount}');
    }
  } finally {
    solver.dispose();
  }
}
```

### Options, Info, and Memory Management

- **Options**: Configure solver behavior through typed getters and setters on
  `solver.options` (for example `solver.options.outputFlag = false`,
  `solver.options.timeLimit = 10.0`, `solver.options.mipRelGap = 1e-4`), access
  advanced HiGHS options via `solver.options.advanced`, or reset all options
  with `solver.options.reset()`.
- **Info**: Inspect solver metrics after `run()` via `solver.info` (for example
  `solver.info.simplexIterationCount`, `solver.info.mipNodeCount`,
  `solver.info.mipGap`).
- **Warm Starts**: Capture and restore LP bases with `solver.basis = basis`,
  full primal/dual solutions with `solver.solution = Solution(...)`, or partial
  MIP starts with `solver.setSparseSolution(...)`.
- **Memory Management**: `Solver` attaches a `NativeFinalizer` so native memory
  is freed on garbage collection. Call `solver.dispose()` in a `try`/`finally`
  block when solving many models to release native memory promptly.

## Examples

See the runnable examples under `example/`:

- [highs_example.dart](https://github.com/liamappelbe/highs/blob/main/example/highs_example.dart):
  Basic linear programming (LP) and mixed-integer programming (MIP) workflows.
- [quadratic_programming.dart](https://github.com/liamappelbe/highs/blob/main/example/quadratic_programming.dart):
  Convex quadratic programming (QP) with a sparse Hessian and clearing the
  Hessian to re-solve as an LP.
- [incremental_and_warm_start.dart](https://github.com/liamappelbe/highs/blob/main/example/incremental_and_warm_start.dart):
  Incremental model construction, in-place edits, and LP basis warm-starting.
- [infeasibility_analysis.dart](https://github.com/liamappelbe/highs/blob/main/example/infeasibility_analysis.dart):
  Irreducible Inconsistent Subsystem (IIS) diagnosis and minimum-violation
  feasibility relaxation.
- [multi_objective.dart](https://github.com/liamappelbe/highs/blob/main/example/multi_objective.dart):
  Blended and lexicographic multi-objective optimization with degradation
  tolerances.

For more information on modeling and solver options, see the
[HiGHS](https://highs.dev/) documentation.

## Building

Generally it is not necessary to build HiGHS for ordinary usage. The published
package bundles prebuilt binaries for common targets, so no CMake or C++
compiler is required:

- Linux (`x64`, `arm64`, `riscv64`)
- Android (`arm64`, `x64`)
- macOS (`arm64`, `x64`)
- iOS (`arm64` device, `arm64` and `x64` simulator)
- Windows (`x64`, `arm64`)

If a prebuilt binary is not available for your target platform, or if you want
to compile HiGHS from source locally, the Dart build hook automatically falls
back to building the native HiGHS C++ library using CMake. Local builds require:

- CMake (version 3.15 or newer)
- A C/C++ compiler toolchain (e.g., GCC, Clang, or MSVC)

You can force a local source build in your app's `pubspec.yaml` via hook user
defines:

```yaml
hooks:
  user_defines:
    highs:
      local_build: true
```
