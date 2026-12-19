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
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'highs_bindings.g.dart';
import 'matrix.dart';
import 'solution.dart';
import 'util.dart';

part 'info.g.dart';
part 'options.g.dart';

/// High-level wrapper around a native HiGHS optimization instance.
class Highs implements ffi.Finalizable {
  static final ffi.NativeFinalizer _finalizer = ffi.NativeFinalizer(
    ffi.Native.addressOf<
      ffi.NativeFunction<ffi.Void Function(ffi.Pointer<ffi.Void>)>
    >(Highs_destroy),
  );

  ffi.Pointer<ffi.Void> _pointer;

  /// Creates a new HiGHS solver instance.
  Highs() : _pointer = Highs_create() {
    if (_pointer == ffi.nullptr) {
      throw StateError('Failed to create HiGHS instance.');
    }
    try {
      _finalizer.attach(this, _pointer, detach: this);
    } catch (_) {
      Highs_destroy(_pointer);
      _pointer = ffi.nullptr;
      rethrow;
    }
  }

  /// Returns the HiGHS library version string.
  static String get version => Highs_version().cast<Utf8>().toDartString();

  void _checkNotDisposed() {
    if (isDisposed) {
      throw StateError('Cannot use Highs after it has been disposed.');
    }
  }

  /// Whether this instance has been disposed.
  bool get isDisposed => _pointer == ffi.nullptr;

  /// The underlying native HiGHS pointer.
  ///
  /// Only valid while this [Highs] instance is alive and not disposed. Because
  /// [Highs] implements [ffi.Finalizable], keep this instance reachable for the
  /// duration of any raw FFI calls using this pointer.
  ffi.Pointer<ffi.Void> get pointer {
    _checkNotDisposed();
    return _pointer;
  }

  /// The value used by HiGHS to represent infinity.
  double get infinity => Highs_getInfinity(pointer);

  /// The elapsed wall-clock run time of this instance in seconds.
  double get runTime => Highs_getRunTime(pointer);

  /// The number of columns (variables) in the incumbent model.
  int get numCol => Highs_getNumCol(pointer);

  /// The number of rows (constraints) in the incumbent model.
  int get numRow => Highs_getNumRow(pointer);

  /// The number of nonzeros in the incumbent model's constraint matrix.
  int get numNz => Highs_getNumNz(pointer);

  /// Resets options and clears the incumbent model and solver state.
  void clear() {
    checkStatus(Highs_clear(pointer), 'Highs_clear');
  }

  /// Clears the incumbent model and its solution data, keeping options.
  void clearModel() {
    checkStatus(Highs_clearModel(pointer), 'Highs_clearModel');
  }

  /// Clears all solution data associated with the incumbent model.
  void clearSolver() {
    checkStatus(Highs_clearSolver(pointer), 'Highs_clearSolver');
  }

  /// Typed accessors for HiGHS solver options.
  HighsOptions get options => HighsOptions._(this);

  T _withNativeName<T>(
    String name,
    T Function(
      ffi.Pointer<ffi.Void> ptr,
      Arena arena,
      ffi.Pointer<ffi.Char> namePtr,
    )
    fn,
  ) {
    final p = pointer;
    return using((arena) {
      final namePtr = name.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      return fn(p, arena, namePtr);
    });
  }

  void _setBoolOption(String option, bool value) => _withNativeName(
    option,
    (p, _, optionPtr) => checkStatus(
      Highs_setBoolOptionValue(p, optionPtr, value ? 1 : 0),
      'Highs_setBoolOptionValue',
    ),
  );

  bool _getBoolOption(String option) =>
      _withNativeName(option, (p, arena, optionPtr) {
        final valuePtr = arena<HighsInt>();
        checkStatus(
          Highs_getBoolOptionValue(p, optionPtr, valuePtr),
          'Highs_getBoolOptionValue',
        );
        return valuePtr.value != 0;
      });

  void _setIntOption(String option, int value) {
    checkInt32(value, 'value');
    _withNativeName(
      option,
      (p, _, optionPtr) => checkStatus(
        Highs_setIntOptionValue(p, optionPtr, value),
        'Highs_setIntOptionValue',
      ),
    );
  }

  int _getIntOption(String option) =>
      _withNativeName(option, (p, arena, optionPtr) {
        final valuePtr = arena<HighsInt>();
        checkStatus(
          Highs_getIntOptionValue(p, optionPtr, valuePtr),
          'Highs_getIntOptionValue',
        );
        return valuePtr.value;
      });

  void _setDoubleOption(String option, double value) {
    checkNotNaN(value, 'value');
    _withNativeName(
      option,
      (p, _, optionPtr) => checkStatus(
        Highs_setDoubleOptionValue(p, optionPtr, value),
        'Highs_setDoubleOptionValue',
      ),
    );
  }

  double _getDoubleOption(String option) =>
      _withNativeName(option, (p, arena, optionPtr) {
        final valuePtr = arena<ffi.Double>();
        checkStatus(
          Highs_getDoubleOptionValue(p, optionPtr, valuePtr),
          'Highs_getDoubleOptionValue',
        );
        return valuePtr.value;
      });

  void _setStringOption(String option, String value) =>
      _withNativeName(option, (p, arena, optionPtr) {
        final valuePtr = toNativeCString(
          arena,
          value,
          name: 'value',
          maxBytes: kHighsMaximumStringLength - 1,
        );
        checkStatus(
          Highs_setStringOptionValue(p, optionPtr, valuePtr),
          'Highs_setStringOptionValue',
        );
      });

  String _getStringOption(String option) =>
      _withNativeName(option, (p, arena, optionPtr) {
        final valuePtr = arena<ffi.Char>(kHighsMaximumStringLength);
        checkStatus(
          Highs_getStringOptionValue(p, optionPtr, valuePtr),
          'Highs_getStringOptionValue',
        );
        return valuePtr.cast<Utf8>().toDartString();
      });

  void _resetOptions() {
    checkStatus(Highs_resetOptions(pointer), 'Highs_resetOptions');
  }

  void _passModel({
    required List<double> colCost,
    required List<double> colLower,
    required List<double> colUpper,
    required List<double> rowLower,
    required List<double> rowUpper,
    required Matrix a,
    required HighsObjSense sense,
    required double offset,
    List<HighsVarType>? integrality,
  }) {
    final p = pointer;
    checkFinite(offset, 'offset');
    final numCol = a.cols;
    final numRow = a.rows;
    checkLength(colCost.length, numCol, 'colCost');
    checkLength(colLower.length, numCol, 'colLower');
    checkLength(colUpper.length, numCol, 'colUpper');
    checkLength(rowLower.length, numRow, 'rowLower');
    checkLength(rowUpper.length, numRow, 'rowUpper');
    checkNoNaN(colCost, 'colCost');
    checkNoNaN(colLower, 'colLower');
    checkNoNaN(colUpper, 'colUpper');
    checkNoNaN(rowLower, 'rowLower');
    checkNoNaN(rowUpper, 'rowUpper');
    if (integrality != null) {
      checkLength(integrality.length, numCol, 'integrality');
    }

    using((arena) {
      final colCostPtr = copyDoubleList(arena, colCost);
      final colLowerPtr = copyDoubleList(arena, colLower);
      final colUpperPtr = copyDoubleList(arena, colUpper);
      final rowLowerPtr = copyDoubleList(arena, rowLower);
      final rowUpperPtr = copyDoubleList(arena, rowUpper);
      final aStartPtr = copyIntList(arena, a.start);
      final aIndexPtr = copyIntList(arena, a.index);
      final aValuePtr = copyDoubleList(arena, a.value);

      if (integrality == null) {
        checkStatus(
          Highs_passLp(
            p,
            numCol,
            numRow,
            a.nnz,
            a.format.value,
            sense.value,
            offset,
            colCostPtr,
            colLowerPtr,
            colUpperPtr,
            rowLowerPtr,
            rowUpperPtr,
            aStartPtr,
            aIndexPtr,
            aValuePtr,
          ),
          'Highs_passLp',
        );
      } else {
        final integralityPtr = copyIntList(arena, [
          for (final v in integrality) v.value,
        ]);
        checkStatus(
          Highs_passMip(
            p,
            numCol,
            numRow,
            a.nnz,
            a.format.value,
            sense.value,
            offset,
            colCostPtr,
            colLowerPtr,
            colUpperPtr,
            rowLowerPtr,
            rowUpperPtr,
            aStartPtr,
            aIndexPtr,
            aValuePtr,
            integralityPtr,
          ),
          'Highs_passMip',
        );
      }
    });
  }

  /// Passes a linear program (LP) to HiGHS:
  ///
  ///     min/max  colCost^T * x + offset
  ///     s.t.     rowLower <= a * x <= rowUpper
  ///              colLower <= x <= colUpper
  ///
  /// Use [double.infinity] and `-double.infinity` directly for unbounded
  /// variable or constraint limits.
  void passLp({
    required List<double> colCost,
    required List<double> colLower,
    required List<double> colUpper,
    required List<double> rowLower,
    required List<double> rowUpper,
    required Matrix a,
    HighsObjSense sense = HighsObjSense.minimize,
    double offset = 0.0,
  }) => _passModel(
    colCost: colCost,
    colLower: colLower,
    colUpper: colUpper,
    rowLower: rowLower,
    rowUpper: rowUpper,
    a: a,
    sense: sense,
    offset: offset,
  );

  /// Passes a mixed-integer linear program (MIP) to HiGHS:
  ///
  ///     min/max  colCost^T * x + offset
  ///     s.t.     rowLower <= a * x <= rowUpper
  ///              colLower <= x <= colUpper
  ///              x_j satisfies integrality[j]
  ///
  /// Use [double.infinity] and `-double.infinity` directly for unbounded
  /// variable or constraint limits.
  void passMip({
    required List<double> colCost,
    required List<double> colLower,
    required List<double> colUpper,
    required List<double> rowLower,
    required List<double> rowUpper,
    required Matrix a,
    required List<HighsVarType> integrality,
    HighsObjSense sense = HighsObjSense.minimize,
    double offset = 0.0,
  }) => _passModel(
    colCost: colCost,
    colLower: colLower,
    colUpper: colUpper,
    rowLower: rowLower,
    rowUpper: rowUpper,
    a: a,
    integrality: integrality,
    sense: sense,
    offset: offset,
  );

  /// Adds a continuous ([HighsVarType.continuous]) variable with zero
  /// objective cost and bounds `[lower, upper]`, returning its 0-based column
  /// index.
  ///
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  int addVar({required double lower, required double upper}) {
    final p = pointer;
    checkNotNaN(lower, 'lower');
    checkNotNaN(upper, 'upper');
    final index = Highs_getNumCol(p);
    checkStatus(Highs_addVar(p, lower, upper), 'Highs_addVar');
    return index;
  }

  /// Adds multiple continuous ([HighsVarType.continuous]) variables with zero
  /// objective cost and bounds `[lower[i], upper[i]]`.
  ///
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  void addVars({required List<double> lower, required List<double> upper}) {
    final p = pointer;
    final count = lower.length;
    checkLength(upper.length, count, 'upper');
    checkInt32(count, 'lower.length');
    checkNoNaN(lower, 'lower');
    checkNoNaN(upper, 'upper');
    using((arena) {
      final lowerPtr = copyDoubleList(arena, lower);
      final upperPtr = copyDoubleList(arena, upper);
      checkStatus(Highs_addVars(p, count, lowerPtr, upperPtr), 'Highs_addVars');
    });
  }

  /// Adds a continuous ([HighsVarType.continuous]) column (variable) with
  /// objective coefficient [cost], bounds `[lower, upper]`, and optional
  /// sparse row entries ([indices], [values]), returning its 0-based column
  /// index.
  ///
  /// [indices] must contain distinct 0-based row indices in `[0, numRow)`,
  /// and [values] must have the same length with finite entries.
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  int addCol({
    required double cost,
    required double lower,
    required double upper,
    List<int> indices = const [],
    List<double> values = const [],
  }) {
    final p = pointer;
    checkNotNaN(cost, 'cost');
    checkNotNaN(lower, 'lower');
    checkNotNaN(upper, 'upper');
    final index = Highs_getNumCol(p);
    withSparseEntry(indices, values, Highs_getNumRow(p), (
      nnz,
      indexPtr,
      valuePtr,
    ) {
      checkStatus(
        Highs_addCol(p, cost, lower, upper, nnz, indexPtr, valuePtr),
        'Highs_addCol',
      );
    });
    return index;
  }

  /// Adds multiple continuous ([HighsVarType.continuous]) columns (variables)
  /// with objective coefficients [cost], bounds `[lower[i], upper[i]]`, and
  /// optional sparse constraint matrix [a].
  ///
  /// When provided, [a] must have [HighsMatrixFormat.colwise] format,
  /// `a.rows == numRow`, and `a.cols == cost.length`.
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  void addCols({
    required List<double> cost,
    required List<double> lower,
    required List<double> upper,
    Matrix? a,
  }) {
    final p = pointer;
    final count = cost.length;
    checkNoNaN(cost, 'cost');
    withBatchBoundsAndMatrix(
      count: count,
      countName: 'cost.length',
      lower: lower,
      upper: upper,
      a: a,
      expectedFormat: HighsMatrixFormat.colwise,
      expectedRows: Highs_getNumRow(p),
      expectedRowsLabel: 'numRow',
      expectedCols: count,
      expectedColsLabel: 'cost.length',
      fn: (arena, lowerPtr, upperPtr, nnz, startsPtr, indexPtr, valuePtr) {
        final costPtr = copyDoubleList(arena, cost);
        checkStatus(
          Highs_addCols(
            p,
            count,
            costPtr,
            lowerPtr,
            upperPtr,
            nnz,
            startsPtr,
            indexPtr,
            valuePtr,
          ),
          'Highs_addCols',
        );
      },
    );
  }

  /// Adds a row (linear constraint) with bounds `[lower, upper]` and optional
  /// sparse column entries ([indices], [values]), returning its 0-based row
  /// index.
  ///
  /// [lower] defaults to `-double.infinity` and [upper] defaults to
  /// [double.infinity]. [indices] must contain distinct 0-based column indices
  /// in `[0, numCol)`, and [values] must have the same length with finite
  /// entries.
  int addRow({
    double lower = -double.infinity,
    double upper = double.infinity,
    List<int> indices = const [],
    List<double> values = const [],
  }) {
    final p = pointer;
    checkNotNaN(lower, 'lower');
    checkNotNaN(upper, 'upper');
    final index = Highs_getNumRow(p);
    withSparseEntry(indices, values, Highs_getNumCol(p), (
      nnz,
      indexPtr,
      valuePtr,
    ) {
      checkStatus(
        Highs_addRow(p, lower, upper, nnz, indexPtr, valuePtr),
        'Highs_addRow',
      );
    });
    return index;
  }

  /// Adds multiple rows (linear constraints) with bounds `[lower[i], upper[i]]`
  /// and optional sparse constraint matrix [a].
  ///
  /// When provided, [a] must have [HighsMatrixFormat.rowwise] format,
  /// `a.rows == lower.length`, and `a.cols == numCol`.
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  void addRows({
    required List<double> lower,
    required List<double> upper,
    Matrix? a,
  }) {
    final p = pointer;
    final count = lower.length;
    withBatchBoundsAndMatrix(
      count: count,
      countName: 'lower.length',
      lower: lower,
      upper: upper,
      a: a,
      expectedFormat: HighsMatrixFormat.rowwise,
      expectedRows: count,
      expectedRowsLabel: 'lower.length',
      expectedCols: Highs_getNumCol(p),
      expectedColsLabel: 'numCol',
      fn: (_, lowerPtr, upperPtr, nnz, startsPtr, indexPtr, valuePtr) {
        checkStatus(
          Highs_addRows(
            p,
            count,
            lowerPtr,
            upperPtr,
            nnz,
            startsPtr,
            indexPtr,
            valuePtr,
          ),
          'Highs_addRows',
        );
      },
    );
  }

  /// Optimizes the incumbent model and returns its [HighsModelStatus].
  HighsModelStatus run() {
    checkStatus(Highs_run(pointer), 'Highs_run');
    return modelStatus;
  }

  /// The optimization status of the incumbent model.
  HighsModelStatus get modelStatus =>
      HighsModelStatus.fromValue(Highs_getModelStatus(pointer));

  /// The objective value of the incumbent solution.
  double get objectiveValue => Highs_getObjectiveValue(pointer);

  /// Returns a snapshot copy of the primal and (when available) dual solution
  /// vectors for the incumbent model.
  ///
  /// Throws a [HighsException] when no primal solution is available (for
  /// example, before [run] has been called or on an infeasible model without a
  /// primal solution).
  HighsSolution get solution {
    final p = pointer;
    final hasDual = info.dualSolutionStatus != HighsSolutionStatus.none;
    final nCol = Highs_getNumCol(p);
    final nRow = Highs_getNumRow(p);
    return using((arena) {
      ffi.Pointer<ffi.Double> alloc(int n) =>
          n > 0 ? arena<ffi.Double>(n) : ffi.nullptr;
      Float64List copy(ffi.Pointer<ffi.Double> ptr, int n) =>
          n > 0 ? Float64List.fromList(ptr.asTypedList(n)) : Float64List(0);

      final colValuePtr = alloc(nCol);
      final colDualPtr = hasDual ? alloc(nCol) : ffi.nullptr;
      final rowValuePtr = alloc(nRow);
      final rowDualPtr = hasDual ? alloc(nRow) : ffi.nullptr;
      checkStatus(
        Highs_getSolution(p, colValuePtr, colDualPtr, rowValuePtr, rowDualPtr),
        'Highs_getSolution',
      );
      return HighsSolution(
        colValue: copy(colValuePtr, nCol),
        colDual: hasDual ? copy(colDualPtr, nCol) : null,
        rowValue: copy(rowValuePtr, nRow),
        rowDual: hasDual ? copy(rowDualPtr, nRow) : null,
      );
    });
  }

  /// Typed read-only accessors for HiGHS solver info.
  HighsInfo get info => HighsInfo._(this);

  int _getIntInfo(String info) => _withNativeName(info, (p, arena, infoPtr) {
    final valuePtr = arena<HighsInt>();
    checkStatus(
      Highs_getIntInfoValue(p, infoPtr, valuePtr),
      'Highs_getIntInfoValue',
    );
    return valuePtr.value;
  });

  double _getDoubleInfo(String info) =>
      _withNativeName(info, (p, arena, infoPtr) {
        final valuePtr = arena<ffi.Double>();
        checkStatus(
          Highs_getDoubleInfoValue(p, infoPtr, valuePtr),
          'Highs_getDoubleInfoValue',
        );
        return valuePtr.value;
      });

  int _getInt64Info(String info) => _withNativeName(info, (p, arena, infoPtr) {
    final valuePtr = arena<ffi.Int64>();
    checkStatus(
      Highs_getInt64InfoValue(p, infoPtr, valuePtr),
      'Highs_getInt64InfoValue',
    );
    return valuePtr.value;
  });

  /// Releases native HiGHS resources.
  ///
  /// Safe to call multiple times.
  void dispose() {
    if (isDisposed) return;
    final p = _pointer;
    _pointer = ffi.nullptr;
    _finalizer.detach(this);
    Highs_destroy(p);
  }
}
