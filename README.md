# package:highs

[![pub package](https://img.shields.io/pub/v/highs.svg)](https://pub.dev/packages/highs)
[![Build Status](https://github.com/liamappelbe/highs/workflows/CI/badge.svg)](https://github.com/liamappelbe/highs/actions?query=workflow%3ACI+branch%3Amain)

Dart bindings for the [HiGHS](https://highs.dev/) optimization solver.

HiGHS is a high-performance open-source solver for linear programming (LP),
mixed-integer linear programming (MIP), and convex quadratic programming (QP).

## Features

- **High-level Dart API**: Idiomatic wrappers around the HiGHS C API, including
  `Highs`, `Matrix`, `HighsSolution`, and typed `HighsOptions` / `HighsInfo`
  accessors.
- **Automatic Memory Management**: Native instances are freed automatically via
  `NativeFinalizer`, and can also be released eagerly with `dispose()`.
- **Prebuilt Cross-Platform Binaries**: Bundled native libraries via Dart build
  hooks for Linux, Android, macOS, iOS, and Windows, with automatic CMake
  fallback.
- **Raw FFI Access**: All generated `Highs_*` C API bindings are exported for
  low-level use (such as quadratic objectives, incremental model edits, or
  file I/O).

## Usage

### Linear Programming (LP)

```dart
import 'package:highs/highs.dart';

void main() {
  final highs = Highs();
  try {
    highs.options.outputFlag = false;

    highs.passLp(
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
      sense: HighsObjSense.minimize,
      offset: 3.0,
    );

    final status = highs.run();
    if (status == HighsModelStatus.optimal) {
      print('Objective: ${highs.objectiveValue}');
      print('Solution: ${highs.solution.colValue}');
      print('Iterations: ${highs.info.simplexIterationCount}');
    }
  } finally {
    highs.dispose();
  }
}
```

### Mixed-Integer Programming (MIP)

```dart
import 'package:highs/highs.dart';

void main() {
  final highs = Highs();
  try {
    highs.options.outputFlag = false;

    highs.passMip(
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
      integrality: [HighsVarType.integer, HighsVarType.integer],
      sense: HighsObjSense.maximize,
    );

    final status = highs.run();
    if (status == HighsModelStatus.optimal) {
      print('Objective: ${highs.objectiveValue}');
      print('Solution: ${highs.solution.colValue}');
      print('MIP nodes: ${highs.info.mipNodeCount}');
    }
  } finally {
    highs.dispose();
  }
}
```

### Options, Info, and Memory Management

- **Options**: Configure solver behavior through typed getters and setters on
  `highs.options` (for example `highs.options.outputFlag = false`,
  `highs.options.timeLimit = 10.0`, `highs.options.mipRelGap = 1e-4`), access
  advanced HiGHS options via `highs.options.advanced`, or reset all options
  with `highs.options.reset()`.
- **Info**: Inspect solver metrics after `run()` via `highs.info` (for example
  `highs.info.simplexIterationCount`, `highs.info.mipNodeCount`,
  `highs.info.mipGap`).
- **Memory Management**: `Highs` attaches a `NativeFinalizer` so native memory
  is freed on garbage collection. Call `highs.dispose()` in a `try`/`finally`
  block when solving many models to release native memory promptly.

See [example/highs_example.dart](example/highs_example.dart) for a complete
runnable example. For more information on modeling and solver options, see the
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
