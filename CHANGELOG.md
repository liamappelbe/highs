## 1.1.0-wip

- Add optional `integrality` parameter to `Solver.addVar`, `Solver.addVars`,
  `Solver.addCol`, and `Solver.addCols`.
- Add `CsrMatrixBuilder` and `CscMatrixBuilder` for incremental compressed
  sparse matrix construction.

## 1.0.1

- Fix a minor issue where the published package was missing lib/src/.

## 1.0.0

- Initial release with Dart FFI bindings and high-level API for HiGHS v1.16.1.
- Supports LP, MIP, and convex QP solving, incremental model construction and
  in-place editing, basis and solution warm starts, model/solution file I/O,
  IIS and feasibility relaxation, multi-objective optimization, and typed
  options/info accessors.
- Bundles prebuilt native libraries for Linux, Android, macOS, iOS, and
  Windows via Dart build hooks with CMake source fallback.
