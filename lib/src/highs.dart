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
import 'util.dart';

part 'info.g.dart';
part 'options.g.dart';
part 'solution.dart';

/// High-level wrapper around a native HiGHS optimization instance.
class Highs implements ffi.Finalizable {
  static final ffi.NativeFinalizer _finalizer = ffi.NativeFinalizer(
    ffi.Native.addressOf<
      ffi.NativeFunction<ffi.Void Function(ffi.Pointer<ffi.Void>)>
    >(Highs_destroy),
  );

  ffi.Pointer<ffi.Void> _pointer;
  bool _isDisposed = false;

  /// Creates a new HiGHS solver instance.
  Highs() : _pointer = Highs_create() {
    if (_pointer == ffi.nullptr) {
      throw StateError('Failed to create HiGHS instance.');
    }
    _finalizer.attach(this, _pointer, detach: this);
  }

  /// Returns the HiGHS library version string.
  static String get version => Highs_version().cast<Utf8>().toDartString();

  void _checkNotDisposed() {
    if (_isDisposed) {
      throw StateError('Cannot use Highs after it has been disposed.');
    }
  }

  /// Whether this instance has been disposed.
  bool get isDisposed => _isDisposed;

  /// The underlying native HiGHS pointer.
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

  /// Sets a bool-valued option.
  void setBoolOption(String option, bool value) {
    final p = pointer;
    using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      checkStatus(
        Highs_setBoolOptionValue(p, optionPtr, value ? 1 : 0),
        'Highs_setBoolOptionValue',
      );
    });
  }

  /// Gets the current value of a bool-valued option.
  bool getBoolOption(String option) {
    final p = pointer;
    return using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<HighsInt>();
      checkStatus(
        Highs_getBoolOptionValue(p, optionPtr, valuePtr),
        'Highs_getBoolOptionValue',
      );
      return valuePtr.value != 0;
    });
  }

  /// Sets an int-valued option.
  void setIntOption(String option, int value) {
    final p = pointer;
    using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      checkStatus(
        Highs_setIntOptionValue(p, optionPtr, value),
        'Highs_setIntOptionValue',
      );
    });
  }

  /// Gets the current value of an int-valued option.
  int getIntOption(String option) {
    final p = pointer;
    return using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<HighsInt>();
      checkStatus(
        Highs_getIntOptionValue(p, optionPtr, valuePtr),
        'Highs_getIntOptionValue',
      );
      return valuePtr.value;
    });
  }

  /// Sets a double-valued option.
  void setDoubleOption(String option, double value) {
    final p = pointer;
    using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      checkStatus(
        Highs_setDoubleOptionValue(p, optionPtr, value),
        'Highs_setDoubleOptionValue',
      );
    });
  }

  /// Gets the current value of a double-valued option.
  double getDoubleOption(String option) {
    final p = pointer;
    return using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<ffi.Double>();
      checkStatus(
        Highs_getDoubleOptionValue(p, optionPtr, valuePtr),
        'Highs_getDoubleOptionValue',
      );
      return valuePtr.value;
    });
  }

  /// Sets a string-valued option.
  void setStringOption(String option, String value) {
    final p = pointer;
    using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = value.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      checkStatus(
        Highs_setStringOptionValue(p, optionPtr, valuePtr),
        'Highs_setStringOptionValue',
      );
    });
  }

  /// Gets the current value of a string-valued option.
  String getStringOption(String option) {
    final p = pointer;
    return using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<ffi.Char>(kHighsMaximumStringLength);
      checkStatus(
        Highs_getStringOptionValue(p, optionPtr, valuePtr),
        'Highs_getStringOptionValue',
      );
      return valuePtr.cast<Utf8>().toDartString();
    });
  }

  /// Resets all options to their default values.
  void resetOptions() {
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
    final numCol = a.cols;
    final numRow = a.rows;
    checkLength(colCost.length, numCol, 'colCost');
    checkLength(colLower.length, numCol, 'colLower');
    checkLength(colUpper.length, numCol, 'colUpper');
    checkLength(rowLower.length, numRow, 'rowLower');
    checkLength(rowUpper.length, numRow, 'rowUpper');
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

  /// Passes a linear program (LP) to HiGHS.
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

  /// Passes a mixed-integer linear program (MIP) to HiGHS.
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

  /// The primal and dual solution vectors for the incumbent model.
  HighsSolution get solution {
    final p = pointer;
    final nCol = Highs_getNumCol(p);
    final nRow = Highs_getNumRow(p);
    return using((arena) {
      ffi.Pointer<ffi.Double> alloc(int n) =>
          n > 0 ? arena<ffi.Double>(n) : ffi.nullptr;
      Float64List copy(ffi.Pointer<ffi.Double> ptr, int n) =>
          n > 0 ? Float64List.fromList(ptr.asTypedList(n)) : Float64List(0);

      final colValuePtr = alloc(nCol);
      final colDualPtr = alloc(nCol);
      final rowValuePtr = alloc(nRow);
      final rowDualPtr = alloc(nRow);
      checkStatus(
        Highs_getSolution(p, colValuePtr, colDualPtr, rowValuePtr, rowDualPtr),
        'Highs_getSolution',
      );
      return HighsSolution(
        colValue: copy(colValuePtr, nCol),
        colDual: copy(colDualPtr, nCol),
        rowValue: copy(rowValuePtr, nRow),
        rowDual: copy(rowDualPtr, nRow),
      );
    });
  }

  /// Typed read-only accessors for HiGHS solver info.
  HighsInfo get info => HighsInfo._(this);

  /// Gets an int-valued info item (e.g. `'simplex_iteration_count'`).
  int getIntInfo(String info) {
    final p = pointer;
    return using((arena) {
      final infoPtr = info.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<HighsInt>();
      checkStatus(
        Highs_getIntInfoValue(p, infoPtr, valuePtr),
        'Highs_getIntInfoValue',
      );
      return valuePtr.value;
    });
  }

  /// Gets a double-valued info item (e.g. `'mip_gap'`).
  double getDoubleInfo(String info) {
    final p = pointer;
    return using((arena) {
      final infoPtr = info.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<ffi.Double>();
      checkStatus(
        Highs_getDoubleInfoValue(p, infoPtr, valuePtr),
        'Highs_getDoubleInfoValue',
      );
      return valuePtr.value;
    });
  }

  /// Gets an int64-valued info item (e.g. `'mip_node_count'`).
  int getInt64Info(String info) {
    final p = pointer;
    return using((arena) {
      final infoPtr = info.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<ffi.Int64>();
      checkStatus(
        Highs_getInt64InfoValue(p, infoPtr, valuePtr),
        'Highs_getInt64InfoValue',
      );
      return valuePtr.value;
    });
  }

  /// Releases native HiGHS resources.
  ///
  /// Safe to call multiple times.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _finalizer.detach(this);
    Highs_destroy(_pointer);
    _pointer = ffi.nullptr;
  }
}
