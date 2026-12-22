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

import 'package:ffi/ffi.dart';

import 'basis.dart';
import 'highs_bindings.g.dart';
import 'iis.dart';
import 'linear_objective.dart';
import 'matrix.dart';
import 'solution.dart';
import 'types.dart';
import 'util.dart';

part 'info.g.dart';
part 'options.g.dart';

/// High-level wrapper around a native HiGHS optimization instance.
class Solver implements ffi.Finalizable {
  static final ffi.NativeFinalizer _finalizer = ffi.NativeFinalizer(
    ffi.Native.addressOf<
      ffi.NativeFunction<ffi.Void Function(ffi.Pointer<ffi.Void>)>
    >(Highs_destroy),
  );

  ffi.Pointer<ffi.Void> _pointer;

  /// Creates a new HiGHS solver instance.
  Solver() : _pointer = Highs_create() {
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

  /// Whether this instance has been disposed.
  bool get isDisposed => _pointer == ffi.nullptr;

  /// The underlying native HiGHS pointer.
  ///
  /// Only valid while this [Solver] instance is alive and not disposed. Because
  /// [Solver] implements [ffi.Finalizable], keep this instance reachable for
  /// the duration of any raw FFI calls using this pointer.
  ffi.Pointer<ffi.Void> get pointer {
    if (isDisposed) {
      throw StateError('Cannot use Solver after it has been disposed.');
    }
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

  /// The number of nonzeros in the incumbent model's quadratic objective
  /// Hessian.
  ///
  /// Returns `0` for models without a Hessian (such as LPs and MIPs). For
  /// models with a non-empty Hessian, HiGHS stores the matrix in
  /// lower-triangular format with explicit `0.0` diagonal entries for every
  /// column `0..numCol - 1`, so this count includes those explicit zero
  /// diagonals.
  int get hessianNumNz => Highs_getHessianNumNz(pointer);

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
  Options get options => Options._(this);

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

  int _readInt(
    int Function(ffi.Pointer<ffi.Void> p, ffi.Pointer<HighsInt> out) fn,
    String operation,
  ) {
    final p = pointer;
    return using((arena) {
      final out = arena<HighsInt>();
      checkStatus(fn(p, out), operation);
      return out.value;
    });
  }

  double _readDouble(
    int Function(ffi.Pointer<ffi.Void> p, ffi.Pointer<ffi.Double> out) fn,
    String operation,
  ) {
    final p = pointer;
    return using((arena) {
      final out = arena<ffi.Double>();
      checkStatus(fn(p, out), operation);
      return out.value;
    });
  }

  int _getIntByName(
    String name,
    int Function(
      ffi.Pointer<ffi.Void> p,
      ffi.Pointer<ffi.Char> namePtr,
      ffi.Pointer<HighsInt> out,
    )
    fn,
    String operation,
  ) => _withNativeName(name, (p, arena, namePtr) {
    final out = arena<HighsInt>();
    checkStatus(fn(p, namePtr, out), operation);
    return out.value;
  });

  double _getDoubleByName(
    String name,
    int Function(
      ffi.Pointer<ffi.Void> p,
      ffi.Pointer<ffi.Char> namePtr,
      ffi.Pointer<ffi.Double> out,
    )
    fn,
    String operation,
  ) => _withNativeName(name, (p, arena, namePtr) {
    final out = arena<ffi.Double>();
    checkStatus(fn(p, namePtr, out), operation);
    return out.value;
  });

  void _setBoolOption(String option, bool value) => _withNativeName(
    option,
    (p, _, optionPtr) => checkStatus(
      Highs_setBoolOptionValue(p, optionPtr, value ? 1 : 0),
      'Highs_setBoolOptionValue',
    ),
  );

  bool _getBoolOption(String option) =>
      _getIntByName(
        option,
        Highs_getBoolOptionValue,
        'Highs_getBoolOptionValue',
      ) !=
      0;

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
      _getIntByName(option, Highs_getIntOptionValue, 'Highs_getIntOptionValue');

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

  double _getDoubleOption(String option) => _getDoubleByName(
    option,
    Highs_getDoubleOptionValue,
    'Highs_getDoubleOptionValue',
  );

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

  /// Passes a complete optimization model (LP, MIP, or QP) to HiGHS:
  ///
  ///     min/max  0.5 * x^T * Q * x + colCost^T * x + offset
  ///     s.t.     rowLower <= a * x <= rowUpper
  ///              colLower <= x <= colUpper
  ///              x_j satisfies integrality[j]  (when provided)
  ///
  /// Use [double.infinity] and `-double.infinity` directly for unbounded
  /// variable or constraint limits.
  ///
  /// When [hessian] is provided, it must be a square [MatrixFormat.colwise]
  /// (CSC) matrix of dimension `a.cols x a.cols`, interpreted according to
  /// [hessianFormat] (defaulting to [HessianFormat.square]). An all-zero
  /// [hessian] (`hessian.nnz == 0`) is equivalent to passing `hessian: null`.
  /// For convex optimization, `Q` must be positive semi-definite for
  /// [ObjectiveSense.minimize] or negative semi-definite for
  /// [ObjectiveSense.maximize].
  ///
  /// HiGHS does not solve mixed-integer quadratic programs (MIQP): passing both
  /// a non-empty [hessian] and non-continuous [integrality] loads the model,
  /// and [run] will throw a [HighsException] unless
  /// `options.advanced.solveRelaxation` is enabled.
  ///
  /// Throws [ArgumentError] on dimension, format, or NaN/non-finite input
  /// violations, and [HighsException] if HiGHS rejects the model (such as an
  /// asymmetric square Hessian).
  void passModel({
    required List<double> colCost,
    required List<double> colLower,
    required List<double> colUpper,
    required List<double> rowLower,
    required List<double> rowUpper,
    required Matrix a,
    Matrix? hessian,
    HessianFormat hessianFormat = HessianFormat.square,
    List<VariableType>? integrality,
    ObjectiveSense sense = ObjectiveSense.minimize,
    double offset = 0.0,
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
    if (hessian != null) {
      checkHessian(hessian, numCol);
    }
    if (integrality != null) {
      checkLength(integrality.length, numCol, 'integrality');
    }

    using((arena) {
      final colCostPtr = copyDoubleList(arena, colCost);
      final colLowerPtr = copyDoubleList(arena, colLower);
      final colUpperPtr = copyDoubleList(arena, colUpper);
      final rowLowerPtr = copyDoubleList(arena, rowLower);
      final rowUpperPtr = copyDoubleList(arena, rowUpper);
      final (aNnz, aStartPtr, aIndexPtr, aValuePtr) = copyOptionalMatrix(
        arena,
        a,
      );
      final (qNnz, qStartPtr, qIndexPtr, qValuePtr) = copyOptionalHessian(
        arena,
        hessian,
      );
      final integralityPtr = copyEnumList(arena, integrality, (e) => e.value);

      checkStatus(
        Highs_passModel(
          p,
          numCol,
          numRow,
          aNnz,
          qNnz,
          a.format.value,
          hessianFormat.value,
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
          qStartPtr,
          qIndexPtr,
          qValuePtr,
          integralityPtr,
        ),
        'Highs_passModel',
      );
    });
  }

  /// Passes a quadratic objective Hessian matrix [hessian] to the incumbent
  /// model, setting the objective to `0.5 * x^T * Q * x + c^T * x + offset`.
  ///
  /// [hessian] must be a square [MatrixFormat.colwise] (CSC) matrix with
  /// `hessian.cols <= numCol`. When `hessian.cols < numCol`, it applies to the
  /// leading columns `0..hessian.cols - 1` and trailing columns have zero
  /// quadratic terms. Passing a `0x0` or all-zero matrix (`hessian.nnz == 0`)
  /// clears any existing Hessian (see also [clearHessian]).
  ///
  /// Use [format] (defaulting to [HessianFormat.square]) to specify whether
  /// [hessian] is stored in full symmetric or lower-triangular CSC form. For
  /// convexity and MIQP restrictions, see [passModel].
  void passHessian(
    Matrix hessian, {
    HessianFormat format = HessianFormat.square,
  }) {
    final p = pointer;
    checkHessian(hessian, Highs_getNumCol(p), allowSmaller: true);
    using((arena) {
      final (qNnz, startPtr, indexPtr, valuePtr) = copyOptionalHessian(
        arena,
        hessian,
      );
      checkStatus(
        Highs_passHessian(
          p,
          qNnz == 0 ? 0 : hessian.cols,
          qNnz,
          format.value,
          startPtr,
          indexPtr,
          valuePtr,
        ),
        'Highs_passHessian',
      );
    });
  }

  /// Clears any quadratic objective Hessian on the incumbent model, returning
  /// it to a linear objective.
  void clearHessian() {
    checkStatus(
      Highs_passHessian(
        pointer,
        0,
        0,
        kHighsHessianFormatTriangular,
        ffi.nullptr,
        ffi.nullptr,
        ffi.nullptr,
      ),
      'Highs_passHessian',
    );
  }

  /// Appends a [LinearObjective] to the incumbent model for multi-objective
  /// optimization.
  ///
  /// See [LinearObjective] for details on blended vs. lexicographic mode
  /// (`options.blendMultiObjectives`), weights, priorities, and tolerances
  /// (leaving both `absTolerance` and `relTolerance` `null` disables
  /// constraining an objective in lower-priority lexicographic stages).
  ///
  /// After a lexicographic solve with more than one objective, [objectiveValue]
  /// is `0.0` (evaluate each objective from `solution.colValue`) and duals and
  /// basis are unavailable (`solution.colDual == null`,
  /// `solution.rowDual == null`).
  ///
  /// Throws an [ArgumentError] if `objective.coefficients.length != numCol`, or
  /// a [HighsException] if HiGHS rejects the objective (for example, if the
  /// model has a quadratic Hessian or a duplicate priority in lexicographic
  /// mode).
  void addLinearObjective(LinearObjective objective) {
    final p = pointer;
    checkLength(
      objective.coefficients.length,
      Highs_getNumCol(p),
      'objective.coefficients',
    );
    using((arena) {
      checkStatus(
        Highs_addLinearObjective(
          p,
          objective.weight,
          objective.offset,
          copyDoubleList(arena, objective.coefficients),
          objective.absTolerance ?? -1.0,
          objective.relTolerance ?? -1.0,
          objective.priority,
        ),
        'Highs_addLinearObjective',
      );
    });
  }

  /// Replaces all multi-objective [LinearObjective] functions on the incumbent
  /// model with [objectives].
  ///
  /// Passing an empty list is equivalent to calling [clearLinearObjectives].
  /// See [LinearObjective] and [addLinearObjective] for details on blended vs.
  /// lexicographic mode (`options.blendMultiObjectives`), weights, priorities,
  /// tolerances, and post-solve behavior.
  ///
  /// Validates all objective lengths and (when `options.blendMultiObjectives`
  /// is `false`) distinct priorities before modifying native state. Throws a
  /// [RangeError] if `objectives.length` or `objectives.length * numCol`
  /// exceeds 32-bit `HighsInt`, an [ArgumentError] on coefficient length
  /// mismatch or duplicate lexicographic priorities, or a [HighsException] if
  /// HiGHS rejects the call (for example, if the model has a quadratic
  /// Hessian).
  void passLinearObjectives(List<LinearObjective> objectives) {
    final p = pointer;
    if (objectives.isEmpty) {
      clearLinearObjectives();
      return;
    }
    final nCol = Highs_getNumCol(p);
    final count = objectives.length;
    checkInt32(count, 'objectives.length');
    final totalCoeffs = count * nCol;
    checkInt32(totalCoeffs, 'objectives.length * numCol');
    for (var i = 0; i < count; i++) {
      checkLength(
        objectives[i].coefficients.length,
        nCol,
        'objectives[$i].coefficients',
      );
    }
    if (count > 1 && !options.blendMultiObjectives) {
      final seenPriorities = <int>{};
      for (var i = 0; i < count; i++) {
        final priority = objectives[i].priority;
        if (!seenPriorities.add(priority)) {
          throw ArgumentError.value(
            priority,
            'objectives[$i].priority',
            'Duplicate priority $priority in lexicographic mode.',
          );
        }
      }
    }
    using((arena) {
      final weightsPtr = allocDoubleList(arena, count);
      final offsetsPtr = allocDoubleList(arena, count);
      final coeffsPtr = allocDoubleList(arena, totalCoeffs);
      final coeffsView = totalCoeffs > 0
          ? coeffsPtr.asTypedList(totalCoeffs)
          : null;
      final absTolPtr = allocDoubleList(arena, count);
      final relTolPtr = allocDoubleList(arena, count);
      final prioritiesPtr = allocIntList(arena, count);

      for (var i = 0; i < count; i++) {
        final obj = objectives[i];
        weightsPtr[i] = obj.weight;
        offsetsPtr[i] = obj.offset;
        if (coeffsView != null) {
          coeffsView.setAll(i * nCol, obj.coefficients);
        }
        absTolPtr[i] = obj.absTolerance ?? -1.0;
        relTolPtr[i] = obj.relTolerance ?? -1.0;
        prioritiesPtr[i] = obj.priority;
      }

      final status = Highs_passLinearObjectives(
        p,
        count,
        weightsPtr,
        offsetsPtr,
        coeffsPtr,
        absTolPtr,
        relTolPtr,
        prioritiesPtr,
      );
      if (status != kHighsStatusOk && status != kHighsStatusWarning) {
        Highs_clearLinearObjectives(p);
        checkStatus(status, 'Highs_passLinearObjectives');
      }
    });
  }

  /// Clears all multi-objective [LinearObjective] functions on the incumbent
  /// model.
  ///
  /// This does not restore the model's original `colCost`, [objectiveOffset],
  /// or [objectiveSense] (which may have been overwritten by a prior
  /// multi-objective solve) and does not invalidate any cached [solution].
  void clearLinearObjectives() {
    checkStatus(
      Highs_clearLinearObjectives(pointer),
      'Highs_clearLinearObjectives',
    );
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
    ObjectiveSense sense = ObjectiveSense.minimize,
    double offset = 0.0,
  }) => passModel(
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
    required List<VariableType> integrality,
    ObjectiveSense sense = ObjectiveSense.minimize,
    double offset = 0.0,
  }) => passModel(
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

  static void _setRangeIntegrality(
    ffi.Pointer<ffi.Void> p,
    Arena arena,
    int startCol,
    List<VariableType>? integrality,
  ) {
    if (integrality == null ||
        integrality.isEmpty ||
        !integrality.any((v) => v != VariableType.continuous)) {
      return;
    }
    final integralityPtr = copyEnumList(arena, integrality, (e) => e.value);
    checkStatus(
      Highs_changeColsIntegralityByRange(
        p,
        startCol,
        startCol + integrality.length - 1,
        integralityPtr,
      ),
      'Highs_changeColsIntegralityByRange',
    );
  }

  /// Adds a variable with zero objective cost, bounds `[lower, upper]`, and
  /// [integrality] (defaulting to [VariableType.continuous]), returning its
  /// 0-based column index.
  ///
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  int addVar({
    required double lower,
    required double upper,
    VariableType integrality = VariableType.continuous,
  }) {
    final p = pointer;
    checkNotNaN(lower, 'lower');
    checkNotNaN(upper, 'upper');
    final index = Highs_getNumCol(p);
    checkStatus(Highs_addVar(p, lower, upper), 'Highs_addVar');
    if (integrality != VariableType.continuous) {
      checkStatus(
        Highs_changeColIntegrality(p, index, integrality.value),
        'Highs_changeColIntegrality',
      );
    }
    return index;
  }

  /// Adds multiple variables with zero objective cost, bounds
  /// `[lower[i], upper[i]]`, and optional [integrality] types (defaulting to
  /// [VariableType.continuous] for all added variables when omitted).
  ///
  /// When provided, [integrality] must have the same length as [lower].
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  void addVars({
    required List<double> lower,
    required List<double> upper,
    List<VariableType>? integrality,
  }) {
    final p = pointer;
    final count = lower.length;
    checkBounds(lower, upper, count, 'lower.length');
    if (integrality != null) {
      checkLength(integrality.length, count, 'integrality');
    }
    final startCol = Highs_getNumCol(p);
    using((arena) {
      final lowerPtr = copyDoubleList(arena, lower);
      final upperPtr = copyDoubleList(arena, upper);
      checkStatus(Highs_addVars(p, count, lowerPtr, upperPtr), 'Highs_addVars');
      _setRangeIntegrality(p, arena, startCol, integrality);
    });
  }

  /// Adds a column (variable) with objective coefficient [cost], bounds
  /// `[lower, upper]`, optional sparse row entries ([indices], [values]), and
  /// [integrality] (defaulting to [VariableType.continuous]), returning its
  /// 0-based column index.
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
    VariableType integrality = VariableType.continuous,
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
    if (integrality != VariableType.continuous) {
      checkStatus(
        Highs_changeColIntegrality(p, index, integrality.value),
        'Highs_changeColIntegrality',
      );
    }
    return index;
  }

  /// Adds multiple columns (variables) with objective coefficients [cost],
  /// bounds `[lower[i], upper[i]]`, optional sparse constraint matrix [a], and
  /// optional [integrality] types (defaulting to [VariableType.continuous] for
  /// all added columns when omitted).
  ///
  /// When provided, [a] must have [MatrixFormat.colwise] format,
  /// `a.rows == numRow`, and `a.cols == cost.length`, and [integrality] must
  /// have the same length as [cost].
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  void addCols({
    required List<double> cost,
    required List<double> lower,
    required List<double> upper,
    Matrix? a,
    List<VariableType>? integrality,
  }) {
    final p = pointer;
    final count = cost.length;
    checkNoNaN(cost, 'cost');
    if (integrality != null) {
      checkLength(integrality.length, count, 'integrality');
    }
    final startCol = Highs_getNumCol(p);
    withBatchBoundsAndMatrix(
      count: count,
      countName: 'cost.length',
      lower: lower,
      upper: upper,
      a: a,
      expectedFormat: MatrixFormat.colwise,
      otherDim: Highs_getNumRow(p),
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
        _setRangeIntegrality(p, arena, startCol, integrality);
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
  /// When provided, [a] must have [MatrixFormat.rowwise] format,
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
      expectedFormat: MatrixFormat.rowwise,
      otherDim: Highs_getNumCol(p),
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

  /// The objective sense of the incumbent model.
  ObjectiveSense get objectiveSense => ObjectiveSense.fromValue(
    _readInt(Highs_getObjectiveSense, 'Highs_getObjectiveSense'),
  );

  /// Sets the objective sense of the incumbent model.
  set objectiveSense(ObjectiveSense sense) {
    checkStatus(
      Highs_changeObjectiveSense(pointer, sense.value),
      'Highs_changeObjectiveSense',
    );
  }

  /// The constant objective offset of the incumbent model.
  double get objectiveOffset =>
      _readDouble(Highs_getObjectiveOffset, 'Highs_getObjectiveOffset');

  /// Sets the constant objective offset of the incumbent model.
  ///
  /// [offset] must be finite.
  set objectiveOffset(double offset) {
    final p = pointer;
    checkFinite(offset, 'offset');
    checkStatus(
      Highs_changeObjectiveOffset(p, offset),
      'Highs_changeObjectiveOffset',
    );
  }

  /// Returns the integrality type of column [col].
  VariableType getColIntegrality(int col) {
    checkIndex(col, Highs_getNumCol(pointer), 'col');
    return VariableType.fromValue(
      _readInt(
        (p, out) => Highs_getColIntegrality(p, col, out),
        'Highs_getColIntegrality',
      ),
    );
  }

  /// Changes the integrality type of column [col].
  void changeColIntegrality(int col, VariableType integrality) {
    final p = pointer;
    checkIndex(col, Highs_getNumCol(p), 'col');
    checkStatus(
      Highs_changeColIntegrality(p, col, integrality.value),
      'Highs_changeColIntegrality',
    );
  }

  /// Changes the integrality types of the columns in [cols].
  ///
  /// [cols] must contain distinct 0-based column indices in `[0, numCol)` and
  /// may be given in any order. [integrality] must have the same length.
  void changeColsIntegrality({
    required List<int> cols,
    required List<VariableType> integrality,
  }) {
    final p = pointer;
    checkLength(integrality.length, cols.length, 'integrality');
    withIndexSet(cols, Highs_getNumCol(p), 'cols', (arena, count, setPtr) {
      final integralityPtr = copyEnumList(arena, integrality, (e) => e.value);
      checkStatus(
        Highs_changeColsIntegralityBySet(p, count, setPtr, integralityPtr),
        'Highs_changeColsIntegralityBySet',
      );
    });
  }

  /// Clears all variable integrality constraints on the incumbent model,
  /// relaxing it to a continuous problem.
  ///
  /// Also clears any cached solution, model status, and basis (even if all
  /// variables are already continuous), while preserving model data and
  /// options.
  void clearIntegrality() {
    final p = pointer;
    checkStatus(Highs_clearIntegrality(p), 'Highs_clearIntegrality');
    // Highs_clearIntegrality only clears lp_.integrality_ without invalidating
    // cached model status or MIP solution data.
    checkStatus(Highs_clearSolver(p), 'Highs_clearSolver');
  }

  /// Changes the objective coefficient of column [col] to [cost].
  void changeColCost(int col, double cost) {
    final p = pointer;
    checkIndex(col, Highs_getNumCol(p), 'col');
    checkNotNaN(cost, 'cost');
    checkStatus(Highs_changeColCost(p, col, cost), 'Highs_changeColCost');
  }

  /// Changes the objective coefficients of the columns in [cols].
  ///
  /// [cols] must contain distinct 0-based column indices in `[0, numCol)` and
  /// may be given in any order. [cost] must have the same length.
  void changeColsCost({required List<int> cols, required List<double> cost}) {
    final p = pointer;
    checkLength(cost.length, cols.length, 'cost');
    checkNoNaN(cost, 'cost');
    withIndexSet(cols, Highs_getNumCol(p), 'cols', (arena, count, setPtr) {
      final costPtr = copyDoubleList(arena, cost);
      checkStatus(
        Highs_changeColsCostBySet(p, count, setPtr, costPtr),
        'Highs_changeColsCostBySet',
      );
    });
  }

  /// Changes the bounds of column [col] to `[lower, upper]`.
  ///
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  void changeColBounds(
    int col, {
    required double lower,
    required double upper,
  }) {
    final p = pointer;
    checkIndex(col, Highs_getNumCol(p), 'col');
    checkNotNaN(lower, 'lower');
    checkNotNaN(upper, 'upper');
    checkStatus(
      Highs_changeColBounds(p, col, lower, upper),
      'Highs_changeColBounds',
    );
  }

  /// Changes the bounds of the columns in [cols] to `[lower[i], upper[i]]`.
  ///
  /// [cols] must contain distinct 0-based column indices in `[0, numCol)` and
  /// may be given in any order. [lower] and [upper] must have the same length.
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  void changeColsBounds({
    required List<int> cols,
    required List<double> lower,
    required List<double> upper,
  }) {
    final p = pointer;
    withIndexSetBounds(
      indices: cols,
      indicesName: 'cols',
      dim: Highs_getNumCol(p),
      lower: lower,
      upper: upper,
      fn: (count, setPtr, lowerPtr, upperPtr) {
        checkStatus(
          Highs_changeColsBoundsBySet(p, count, setPtr, lowerPtr, upperPtr),
          'Highs_changeColsBoundsBySet',
        );
      },
    );
  }

  /// Changes the bounds of row [row] to `[lower, upper]`.
  ///
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  void changeRowBounds(
    int row, {
    required double lower,
    required double upper,
  }) {
    final p = pointer;
    checkIndex(row, Highs_getNumRow(p), 'row');
    checkNotNaN(lower, 'lower');
    checkNotNaN(upper, 'upper');
    checkStatus(
      Highs_changeRowBounds(p, row, lower, upper),
      'Highs_changeRowBounds',
    );
  }

  /// Changes the bounds of the rows in [rows] to `[lower[i], upper[i]]`.
  ///
  /// [rows] must contain distinct 0-based row indices in `[0, numRow)` and may
  /// be given in any order. [lower] and [upper] must have the same length.
  /// Use [double.infinity] and `-double.infinity` for unbounded limits.
  void changeRowsBounds({
    required List<int> rows,
    required List<double> lower,
    required List<double> upper,
  }) {
    final p = pointer;
    withIndexSetBounds(
      indices: rows,
      indicesName: 'rows',
      dim: Highs_getNumRow(p),
      lower: lower,
      upper: upper,
      fn: (count, setPtr, lowerPtr, upperPtr) {
        checkStatus(
          Highs_changeRowsBoundsBySet(p, count, setPtr, lowerPtr, upperPtr),
          'Highs_changeRowsBoundsBySet',
        );
      },
    );
  }

  /// Changes the constraint matrix coefficient at ([row], [col]) to [value].
  ///
  /// [value] must be finite. Passing `0.0` removes an existing nonzero entry.
  void changeCoeff(int row, int col, double value) {
    final p = pointer;
    checkIndex(row, Highs_getNumRow(p), 'row');
    checkIndex(col, Highs_getNumCol(p), 'col');
    checkFinite(value, 'value');
    checkStatus(Highs_changeCoeff(p, row, col, value), 'Highs_changeCoeff');
  }

  /// Deletes the columns at the 0-based indices in [cols].
  ///
  /// [cols] must contain distinct indices in `[0, numCol)` and may be given in
  /// any order. Remaining columns are shifted down in index.
  void deleteCols(List<int> cols) {
    final p = pointer;
    withIndexSet(cols, Highs_getNumCol(p), 'cols', (_, count, setPtr) {
      checkStatus(
        Highs_deleteColsBySet(p, count, setPtr),
        'Highs_deleteColsBySet',
      );
    }, sort: true);
  }

  /// Deletes the rows at the 0-based indices in [rows].
  ///
  /// [rows] must contain distinct indices in `[0, numRow)` and may be given in
  /// any order. Remaining rows are shifted down in index.
  void deleteRows(List<int> rows) {
    final p = pointer;
    withIndexSet(rows, Highs_getNumRow(p), 'rows', (_, count, setPtr) {
      checkStatus(
        Highs_deleteRowsBySet(p, count, setPtr),
        'Highs_deleteRowsBySet',
      );
    }, sort: true);
  }

  /// Optimizes the incumbent model and returns its [ModelStatus].
  ModelStatus run() {
    checkStatus(Highs_run(pointer), 'Highs_run');
    return modelStatus;
  }

  /// Computes and returns an immutable irreducible infeasible subsystem ([Iis])
  /// for the incumbent model.
  ///
  /// Behavior depends on `options.iisStrategy`: the default
  /// [kHighsIisStrategyLight] only detects trivial bound or row-value-bound
  /// infeasibilities. Set `options.iisStrategy` to
  /// [kHighsIisStrategyFromLpRowPriority] or
  /// [kHighsIisStrategyFromLpColPriority] for full LP IIS computation.
  ///
  /// Returns empty `colIndex`/`rowIndex` when the model is feasible
  /// (`colStatus`/`rowStatus` entries [IisStatus.notInConflict]) or when the
  /// light strategy cannot diagnose a nontrivial conflict
  /// ([IisStatus.maybeInConflict]). Columns appearing in conflicting rows may
  /// have bound status [IisBoundStatus.free] when their own bounds are not
  /// needed.
  ///
  /// Only LP models (or the LP relaxation of MIPs) are supported; integer-only
  /// infeasibility is not diagnosed. If HiGHS returns a warning
  /// ([kHighsStatusWarning]), `colStatus` and `rowStatus` on the returned [Iis]
  /// are `null`. Throws a [HighsException] if the native call fails.
  Iis getIis() {
    final p = pointer;
    final nCol = Highs_getNumCol(p);
    final nRow = Highs_getNumRow(p);
    return using((arena) {
      final iisNumColPtr = arena<HighsInt>();
      final iisNumRowPtr = arena<HighsInt>();
      final colIndexPtr = allocIntList(arena, nCol);
      final colBoundPtr = allocIntList(arena, nCol);
      final rowIndexPtr = allocIntList(arena, nRow);
      final rowBoundPtr = allocIntList(arena, nRow);
      final colStatusPtr = allocIntList(arena, nCol);
      final rowStatusPtr = allocIntList(arena, nRow);

      final status = Highs_getIis(
        p,
        iisNumColPtr,
        iisNumRowPtr,
        colIndexPtr,
        rowIndexPtr,
        colBoundPtr,
        rowBoundPtr,
        colStatusPtr,
        rowStatusPtr,
      );
      checkStatus(status, 'Highs_getIis');

      final iisNumCol = iisNumColPtr.value;
      final iisNumRow = iisNumRowPtr.value;
      final colIndex = [for (var i = 0; i < iisNumCol; i++) colIndexPtr[i]];
      final colBound = readEnumList(
        colBoundPtr,
        iisNumCol,
        IisBoundStatus.fromValue,
      );
      // Filter dropped rows (upstream kIisBoundStatusDropped == -1) that
      // HiGHS can leave uncompacted on kHighsStatusWarning (e.g. time limit
      // on a model with free rows).
      final rowIndex = <int>[];
      final rowBound = <IisBoundStatus>[];
      for (var i = 0; i < iisNumRow; i++) {
        final bound = rowBoundPtr[i];
        if (bound < kHighsIisBoundFree) continue;
        rowIndex.add(rowIndexPtr[i]);
        rowBound.add(IisBoundStatus.fromValue(bound));
      }

      // HiGHS only populates col_status/row_status on kHighsStatusOk.
      final hasStatus = status == kHighsStatusOk;
      return Iis(
        colIndex: colIndex,
        rowIndex: rowIndex,
        colBound: colBound,
        rowBound: rowBound,
        colStatus: hasStatus
            ? readEnumList(colStatusPtr, nCol, IisStatus.fromValue)
            : null,
        rowStatus: hasStatus
            ? readEnumList(rowStatusPtr, nRow, IisStatus.fromValue)
            : null,
      );
    });
  }

  /// Solves a feasibility relaxation of the incumbent model by minimizing a
  /// weighted sum of bound and constraint violations.
  ///
  /// Global penalties default to `null` (relaxation disabled). When non-null,
  /// global penalties must be finite and non-negative (`0.0` allows free
  /// relaxation, positive values set the linear violation weight). When
  /// provided, [localLowerPenalty] (length [numCol]), [localUpperPenalty]
  /// (length [numCol]), and [localRhsPenalty] (length [numRow]) override the
  /// corresponding global penalty; negative entries in a local penalty list
  /// forbid relaxing that specific bound.
  ///
  /// Throws an [ArgumentError] if any global penalty is negative or non-finite,
  /// if any local penalty entry is `NaN` or `+double.infinity`, or if any local
  /// penalty list has a mismatched length. Throws a [HighsException] if no
  /// finite bounds are relaxable, if the partially relaxed problem remains
  /// infeasible, or if the native call otherwise fails (restoring the original
  /// model in all cases).
  ///
  /// Supports both LP and MIP models. The original model and [modelStatus] are
  /// restored afterward, while [basis] is invalidated until the next [run];
  /// inspect [solution] (primal `colValue`/`rowValue`; duals are `null`) and
  /// [objectiveValue] (total weighted violation) for the relaxed result.
  void feasibilityRelaxation({
    double? globalLowerPenalty,
    double? globalUpperPenalty,
    double? globalRhsPenalty,
    List<double>? localLowerPenalty,
    List<double>? localUpperPenalty,
    List<double>? localRhsPenalty,
  }) {
    final p = pointer;
    final nCol = Highs_getNumCol(p);
    final nRow = Highs_getNumRow(p);
    void checkAxis(
      double? global,
      String globalName,
      List<double>? local,
      String localName,
      int dim,
    ) {
      if (global != null) {
        checkNonNegativeFinite(global, globalName);
      }
      if (local != null) {
        checkLength(local.length, dim, localName);
        checkPenaltyList(local, localName);
      }
    }

    checkAxis(
      globalLowerPenalty,
      'globalLowerPenalty',
      localLowerPenalty,
      'localLowerPenalty',
      nCol,
    );
    checkAxis(
      globalUpperPenalty,
      'globalUpperPenalty',
      localUpperPenalty,
      'localUpperPenalty',
      nCol,
    );
    checkAxis(
      globalRhsPenalty,
      'globalRhsPenalty',
      localRhsPenalty,
      'localRhsPenalty',
      nRow,
    );
    using((arena) {
      checkStatus(
        Highs_feasibilityRelaxation(
          p,
          globalLowerPenalty ?? -1.0,
          globalUpperPenalty ?? -1.0,
          globalRhsPenalty ?? -1.0,
          copyDoubleList(arena, localLowerPenalty),
          copyDoubleList(arena, localUpperPenalty),
          copyDoubleList(arena, localRhsPenalty),
        ),
        'Highs_feasibilityRelaxation',
      );
    });
  }

  /// The optimization status of the incumbent model.
  ModelStatus get modelStatus =>
      ModelStatus.fromValue(Highs_getModelStatus(pointer));

  /// The objective value of the incumbent solution.
  ///
  /// Returns `0.0` after a lexicographic multi-objective solve with more than
  /// one objective; evaluate individual objectives from `solution.colValue`.
  double get objectiveValue => Highs_getObjectiveValue(pointer);

  /// Returns a snapshot copy of the primal and (when available) dual solution
  /// vectors for the incumbent model.
  ///
  /// Throws a [HighsException] when no primal solution is available (for
  /// example, before [run] has been called or on an infeasible model without a
  /// primal solution).
  Solution get solution {
    final p = pointer;
    final hasDual = info.dualSolutionStatus != SolutionStatus.none;
    final nCol = Highs_getNumCol(p);
    final nRow = Highs_getNumRow(p);
    return using((arena) {
      List<double> view(ffi.Pointer<ffi.Double> ptr, int n) =>
          n > 0 ? ptr.asTypedList(n) : const [];

      final colValuePtr = allocDoubleList(arena, nCol);
      final colDualPtr = hasDual ? allocDoubleList(arena, nCol) : ffi.nullptr;
      final rowValuePtr = allocDoubleList(arena, nRow);
      final rowDualPtr = hasDual ? allocDoubleList(arena, nRow) : ffi.nullptr;
      checkStatus(
        Highs_getSolution(p, colValuePtr, colDualPtr, rowValuePtr, rowDualPtr),
        'Highs_getSolution',
      );
      return Solution(
        colValue: view(colValuePtr, nCol),
        colDual: hasDual ? view(colDualPtr, nCol) : null,
        rowValue: view(rowValuePtr, nRow),
        rowDual: hasDual ? view(rowDualPtr, nRow) : null,
      );
    });
  }

  /// Sets a primal and/or dual warm-start [Solution] for the incumbent model.
  ///
  /// At least one component must be provided (`colValue` or `rowValue`
  /// non-empty, or `colDual` or `rowDual` non-null), with lengths matching
  /// [numCol] / [numRow] when present and all entries finite. HiGHS recomputes
  /// `rowValue` and `colDual` automatically from `colValue` and `rowDual`.
  ///
  /// Clears any cached basis and solution until the next [run]. Infeasible
  /// warm-start solutions are accepted without throwing (`kHighsStatusWarning`).
  /// Passing a solution whose populated vectors all correspond to 0-length
  /// model dimensions throws a [HighsException].
  set solution(Solution value) {
    final p = pointer;
    final colValue = value.colValue;
    final rowValue = value.rowValue;
    final colDual = value.colDual;
    final rowDual = value.rowDual;
    if (colValue.isEmpty &&
        rowValue.isEmpty &&
        colDual == null &&
        rowDual == null) {
      throw ArgumentError('At least one solution vector must be provided.');
    }
    final nCol = Highs_getNumCol(p);
    final nRow = Highs_getNumRow(p);
    if (colValue.isNotEmpty) {
      checkLength(colValue.length, nCol, 'solution.colValue');
      checkFiniteList(colValue, 'solution.colValue');
    }
    if (rowValue.isNotEmpty) {
      checkLength(rowValue.length, nRow, 'solution.rowValue');
      checkFiniteList(rowValue, 'solution.rowValue');
    }
    if (colDual != null) {
      checkLength(colDual.length, nCol, 'solution.colDual');
      checkFiniteList(colDual, 'solution.colDual');
    }
    if (rowDual != null) {
      checkLength(rowDual.length, nRow, 'solution.rowDual');
      checkFiniteList(rowDual, 'solution.rowDual');
    }
    using((arena) {
      checkStatus(
        Highs_setSolution(
          p,
          copyDoubleList(arena, colValue),
          copyDoubleList(arena, rowValue),
          copyDoubleList(arena, colDual),
          copyDoubleList(arena, rowDual),
        ),
        'Highs_setSolution',
      );
    });
  }

  /// Returns a snapshot copy of the current LP [Basis].
  ///
  /// Throws a [HighsException] when no valid basis exists (for example, before
  /// [run] has been called, after solving a MIP, or after [setLogicalBasis]).
  /// After assigning [basis], this getter becomes readable immediately
  /// (reflecting any repairs HiGHS applied to an alien basis), while
  /// `info.basisValidity` is updated on the next [run].
  Basis get basis {
    final p = pointer;
    final nCol = Highs_getNumCol(p);
    final nRow = Highs_getNumRow(p);
    return using((arena) {
      final colPtr = allocIntList(arena, nCol);
      final rowPtr = allocIntList(arena, nRow);
      checkStatus(Highs_getBasis(p, colPtr, rowPtr), 'Highs_getBasis');
      return Basis(
        colStatus: readEnumList(colPtr, nCol, BasisStatus.fromValue),
        rowStatus: readEnumList(rowPtr, nRow, BasisStatus.fromValue),
      );
    });
  }

  /// Sets a warm-start LP [Basis] for the incumbent model.
  ///
  /// `value.colStatus` must have length [numCol] and `value.rowStatus` must
  /// have length [numRow]. HiGHS may repair an alien user-supplied basis so it
  /// is structurally valid. After assigning this setter, [basis] becomes
  /// readable immediately, while `info.basisValidity` is updated on the next
  /// [run].
  set basis(Basis value) {
    final p = pointer;
    final colStatus = value.colStatus;
    final rowStatus = value.rowStatus;
    checkLength(colStatus.length, Highs_getNumCol(p), 'basis.colStatus');
    checkLength(rowStatus.length, Highs_getNumRow(p), 'basis.rowStatus');
    using((arena) {
      final colPtr = copyEnumList(arena, colStatus, (e) => e.value);
      final rowPtr = copyEnumList(arena, rowStatus, (e) => e.value);
      checkStatus(Highs_setBasis(p, colPtr, rowPtr), 'Highs_setBasis');
    });
  }

  /// Invalidates any stored basis so the next [run] starts from a logical
  /// basis (allowing presolve to run).
  void setLogicalBasis() {
    checkStatus(Highs_setLogicalBasis(pointer), 'Highs_setLogicalBasis');
  }

  /// Sets a partial primal warm-start solution for the columns in [cols].
  ///
  /// [cols] must contain distinct 0-based column indices in `[0, numCol)` and
  /// may be given in any order. [values] must have the same length with finite
  /// entries. Passing empty lists is a no-op; non-empty calls clear any cached
  /// basis and solution until the next [run]. Infeasible partial starts are
  /// accepted without throwing.
  void setSparseSolution({
    required List<int> cols,
    required List<double> values,
  }) {
    final p = pointer;
    withSparseEntry(
      cols,
      values,
      Highs_getNumCol(p),
      (count, colsPtr, valuesPtr) {
        checkStatus(
          Highs_setSparseSolution(p, count, colsPtr, valuesPtr),
          'Highs_setSparseSolution',
        );
      },
      indicesName: 'cols',
      skipEmpty: true,
    );
  }

  /// Reads a model from [path] (such as `.mps` or `.lp` format) into this
  /// solver instance, replacing the incumbent model and clearing any previous
  /// solution or basis while preserving solver options.
  ///
  /// Compressed files (such as `.gz`) are not supported because the bundled
  /// HiGHS library is built without zlib (`ZLIB=OFF`).
  ///
  /// Warning: avoid calling [getColName] or [getRowName] on untrusted model
  /// files that may contain names of 512 or more UTF-8 bytes, as upstream
  /// `Highs_getColName`/`Highs_getRowName` copy into a fixed 512-byte C buffer
  /// via `strcpy`.
  ///
  /// Throws an [ArgumentError] if [path] is empty or contains an embedded NUL
  /// character, or a [HighsException] if reading fails.
  void readModel(String path) {
    _withPath(path, Highs_readModel, 'Highs_readModel');
  }

  /// Writes the incumbent model to [path] (such as `.mps` or `.lp` format).
  ///
  /// Warning: HiGHS normalizes missing, duplicate, or invalid column and row
  /// names in place on this [Solver] before writing (returning
  /// `kHighsStatusWarning`, which is accepted). Subsequent [getColName],
  /// [getRowName], [getColByName], and [getRowByName] calls will reflect the
  /// normalized names.
  ///
  /// Throws an [ArgumentError] if [path] is empty or contains an embedded NUL
  /// character, or a [HighsException] if writing fails.
  void writeModel(String path) =>
      _withPath(path, Highs_writeModel, 'Highs_writeModel');

  /// Writes the current solution information (including dual and basis status,
  /// if available) to [path] in HiGHS raw solution format.
  ///
  /// Warning: HiGHS normalizes missing, duplicate, or invalid column and row
  /// names in place on this [Solver] before writing (returning
  /// `kHighsStatusWarning`, which is accepted). Subsequent [getColName],
  /// [getRowName], [getColByName], and [getRowByName] calls will reflect the
  /// normalized names.
  ///
  /// See [writeSolutionPretty] for human-readable output. Throws an
  /// [ArgumentError] if [path] is empty or contains an embedded NUL character,
  /// or a [HighsException] if writing fails.
  void writeSolution(String path) =>
      _withPath(path, Highs_writeSolution, 'Highs_writeSolution');

  /// Writes the current solution information (including dual and basis status,
  /// if available) to [path] in a human-readable format.
  ///
  /// Warning: HiGHS normalizes missing, duplicate, or invalid column and row
  /// names in place on this [Solver] before writing (returning
  /// `kHighsStatusWarning`, which is accepted). Subsequent [getColName],
  /// [getRowName], [getColByName], and [getRowByName] calls will reflect the
  /// normalized names.
  ///
  /// See [writeSolution] for HiGHS raw solution format. Throws an
  /// [ArgumentError] if [path] is empty or contains an embedded NUL character,
  /// or a [HighsException] if writing fails.
  void writeSolutionPretty(String path) =>
      _withPath(path, Highs_writeSolutionPretty, 'Highs_writeSolutionPretty');

  /// Sets the name of the incumbent model to [name].
  ///
  /// Passing an empty string clears the model name. Throws an [ArgumentError]
  /// if [name] contains an embedded NUL character.
  void setModelName(String name) {
    final p = pointer;
    withNativeString(
      name,
      (ptr) => Highs_passModelName(p, ptr),
      'Highs_passModelName',
      name: 'name',
    );
  }

  /// Sets the name of column [col] to [name].
  ///
  /// Throws a [RangeError] if [col] is out of bounds. Throws an [ArgumentError]
  /// if [name] is empty, contains an embedded NUL character, or exceeds 511
  /// UTF-8 bytes (`kHighsMaximumStringLength - 1`). Duplicate names are
  /// accepted by HiGHS with a warning, after which [getColByName] returns
  /// `null` for the duplicated name.
  void setColName(int col, String name) => _setIndexedName(
    col,
    'col',
    Highs_getNumCol,
    name,
    Highs_passColName,
    'Highs_passColName',
  );

  /// Returns the name of column [col], or `null` if it is unnamed.
  ///
  /// Throws a [RangeError] if [col] is out of bounds. Note: upstream
  /// `Highs_getColName` copies into a fixed 512-byte C buffer (511 UTF-8 bytes
  /// plus NUL); avoid calling this on models loaded via [readModel] from
  /// untrusted files that may contain longer names.
  String? getColName(int col) {
    final p = pointer;
    checkIndex(col, Highs_getNumCol(p), 'col');
    return readNativeName(
      (buf) => Highs_getColName(p, col, buf),
      'Highs_getColName',
    );
  }

  /// Returns the 0-based index of the column named [name], or `null` if [name]
  /// is empty, not found, or duplicated.
  ///
  /// Throws an [ArgumentError] if [name] contains an embedded NUL character.
  int? getColByName(String name) {
    final p = pointer;
    return lookupIndexByName(
      name,
      (namePtr, outPtr) => Highs_getColByName(p, namePtr, outPtr),
      'Highs_getColByName',
    );
  }

  /// Sets the name of row [row] to [name].
  ///
  /// Throws a [RangeError] if [row] is out of bounds. Throws an [ArgumentError]
  /// if [name] is empty, contains an embedded NUL character, or exceeds 511
  /// UTF-8 bytes (`kHighsMaximumStringLength - 1`). Duplicate names are
  /// accepted by HiGHS with a warning, after which [getRowByName] returns
  /// `null` for the duplicated name.
  void setRowName(int row, String name) => _setIndexedName(
    row,
    'row',
    Highs_getNumRow,
    name,
    Highs_passRowName,
    'Highs_passRowName',
  );

  /// Returns the name of row [row], or `null` if it is unnamed.
  ///
  /// Throws a [RangeError] if [row] is out of bounds. Note: upstream
  /// `Highs_getRowName` copies into a fixed 512-byte C buffer (511 UTF-8 bytes
  /// plus NUL); avoid calling this on models loaded via [readModel] from
  /// untrusted files that may contain longer names.
  String? getRowName(int row) {
    final p = pointer;
    checkIndex(row, Highs_getNumRow(p), 'row');
    return readNativeName(
      (buf) => Highs_getRowName(p, row, buf),
      'Highs_getRowName',
    );
  }

  /// Returns the 0-based index of the row named [name], or `null` if [name] is
  /// empty, not found, or duplicated.
  ///
  /// Throws an [ArgumentError] if [name] contains an embedded NUL character.
  int? getRowByName(String name) {
    final p = pointer;
    return lookupIndexByName(
      name,
      (namePtr, outPtr) => Highs_getRowByName(p, namePtr, outPtr),
      'Highs_getRowByName',
    );
  }

  void _withPath(
    String path,
    int Function(ffi.Pointer<ffi.Void> p, ffi.Pointer<ffi.Char> ptr) fn,
    String operation,
  ) {
    final p = pointer;
    withNativeString(
      path,
      (ptr) => fn(p, ptr),
      operation,
      name: 'path',
      allowEmpty: false,
    );
  }

  void _setIndexedName(
    int index,
    String indexName,
    int Function(ffi.Pointer<ffi.Void> p) getDim,
    String value,
    int Function(ffi.Pointer<ffi.Void> p, int i, ffi.Pointer<ffi.Char> ptr) fn,
    String operation,
  ) {
    final p = pointer;
    checkIndex(index, getDim(p), indexName);
    withNativeString(
      value,
      (ptr) => fn(p, index, ptr),
      operation,
      name: 'name',
      maxBytes: kHighsMaximumStringLength - 1,
      allowEmpty: false,
    );
  }

  /// Typed read-only accessors for HiGHS solver info.
  Info get info => Info._(this);

  int _getIntInfo(String info) =>
      _getIntByName(info, Highs_getIntInfoValue, 'Highs_getIntInfoValue');

  double _getDoubleInfo(String info) => _getDoubleByName(
    info,
    Highs_getDoubleInfoValue,
    'Highs_getDoubleInfoValue',
  );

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
