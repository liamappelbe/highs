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

import 'dart:convert';
import 'dart:ffi' as ffi;

import 'package:ffi/ffi.dart';

import 'highs_bindings.g.dart';
import 'matrix.dart';

const int _minInt32 = -0x80000000;
const int _maxInt32 = 0x7fffffff;

/// Exception thrown when a HiGHS API call fails.
class HighsException implements Exception {
  final int status;
  final String message;

  HighsException(this.status, this.message);

  @override
  String toString() => 'HighsException: $message (status $status)';
}

/// Throws a [HighsException] if [status] is neither [kHighsStatusOk] nor
/// [kHighsStatusWarning].
void checkStatus(int status, String operation) {
  if (status != kHighsStatusOk && status != kHighsStatusWarning) {
    throw HighsException(status, '$operation failed');
  }
}

/// Throws a [RangeError] if [value] does not fit in a signed 32-bit integer
/// (`HighsInt`).
void checkInt32(int value, [String? name]) {
  if (value < _minInt32 || value > _maxInt32) {
    throw RangeError.range(value, _minInt32, _maxInt32, name);
  }
}

/// Converts [value] to a NUL-terminated UTF-8 C string allocated in [arena].
///
/// Throws an [ArgumentError] if [allowEmpty] is false and [value] is empty,
/// if [value] contains an embedded NUL character (`\u0000`), or if [maxBytes]
/// is provided and the UTF-8 encoding exceeds [maxBytes] bytes.
ffi.Pointer<ffi.Char> toNativeCString(
  Arena arena,
  String value, {
  String? name,
  int? maxBytes,
  bool allowEmpty = true,
}) {
  if (!allowEmpty && value.isEmpty) {
    throw ArgumentError.value(value, name, 'String must not be empty.');
  }
  if (value.contains('\u0000')) {
    throw ArgumentError.value(
      value,
      name,
      'String must not contain embedded NUL characters.',
    );
  }
  final bytes = utf8.encode(value);
  if (maxBytes != null && bytes.length > maxBytes) {
    throw ArgumentError.value(
      value,
      name,
      'UTF-8 byte length (${bytes.length}) exceeds maximum ($maxBytes).',
    );
  }
  final ptr = arena<ffi.Uint8>(bytes.length + 1);
  ptr.asTypedList(bytes.length).setAll(0, bytes);
  ptr[bytes.length] = 0;
  return ptr.cast<ffi.Char>();
}

/// Marshals [value] via [toNativeCString], invokes [fn], and checks the
/// returned HiGHS status for [operation].
void withNativeString(
  String value,
  int Function(ffi.Pointer<ffi.Char> ptr) fn,
  String operation, {
  String? name,
  int? maxBytes,
  bool allowEmpty = true,
}) {
  using((arena) {
    final ptr = toNativeCString(
      arena,
      value,
      name: name,
      maxBytes: maxBytes,
      allowEmpty: allowEmpty,
    );
    checkStatus(fn(ptr), operation);
  });
}

/// Reads a HiGHS name into a fixed-size [kHighsMaximumStringLength]-byte
/// buffer using [fn].
///
/// Returns `null` if [fn] reports [kHighsStatusError] or writes an empty
/// string (for unnamed slots in partially-named models).
String? readNativeName(
  int Function(ffi.Pointer<ffi.Char> buf) fn,
  String operation,
) {
  return using((arena) {
    final buf = arena<ffi.Char>(kHighsMaximumStringLength);
    final status = fn(buf);
    if (status == kHighsStatusError) return null;
    checkStatus(status, operation);
    final value = buf.cast<Utf8>().toDartString();
    return value.isEmpty ? null : value;
  });
}

/// Looks up a HiGHS index by [name] using [fn].
///
/// Throws an [ArgumentError] if [name] contains an embedded NUL character.
/// Returns `null` if [name] is empty or if [fn] reports [kHighsStatusError].
int? lookupIndexByName(
  String name,
  int Function(ffi.Pointer<ffi.Char> namePtr, ffi.Pointer<HighsInt> outPtr) fn,
  String operation,
) {
  if (name.isEmpty) return null;
  return using((arena) {
    final namePtr = toNativeCString(arena, name, name: 'name');
    final outPtr = arena<HighsInt>();
    final status = fn(namePtr, outPtr);
    if (status == kHighsStatusError) return null;
    checkStatus(status, operation);
    return outPtr.value;
  });
}

abstract interface class NativeEnum {
  int get value;
}

T _enumFromValue<T extends NativeEnum>(List<T> values, int value, String name) {
  for (final e in values) {
    if (e.value == value) return e;
  }
  throw ArgumentError.value(value, 'value', 'Unknown $name');
}

enum ModelStatus implements NativeEnum {
  notSet(kHighsModelStatusNotset),
  loadError(kHighsModelStatusLoadError),
  modelError(kHighsModelStatusModelError),
  presolveError(kHighsModelStatusPresolveError),
  solveError(kHighsModelStatusSolveError),
  postsolveError(kHighsModelStatusPostsolveError),
  modelEmpty(kHighsModelStatusModelEmpty),
  optimal(kHighsModelStatusOptimal),
  infeasible(kHighsModelStatusInfeasible),
  unboundedOrInfeasible(kHighsModelStatusUnboundedOrInfeasible),
  unbounded(kHighsModelStatusUnbounded),
  objectiveBound(kHighsModelStatusObjectiveBound),
  objectiveTarget(kHighsModelStatusObjectiveTarget),
  timeLimit(kHighsModelStatusTimeLimit),
  iterationLimit(kHighsModelStatusIterationLimit),
  unknown(kHighsModelStatusUnknown),
  solutionLimit(kHighsModelStatusSolutionLimit),
  interrupt(kHighsModelStatusInterrupt),
  memoryLimit(kHighsModelStatusMemoryLimit),
  highsInterrupt(kHighsModelStatusHighsInterrupt);

  @override
  final int value;

  const ModelStatus(this.value);

  static ModelStatus fromValue(int value) =>
      _enumFromValue(values, value, 'ModelStatus');
}

enum ObjectiveSense implements NativeEnum {
  minimize(kHighsObjSenseMinimize),
  maximize(kHighsObjSenseMaximize);

  @override
  final int value;

  const ObjectiveSense(this.value);

  static ObjectiveSense fromValue(int value) =>
      _enumFromValue(values, value, 'ObjectiveSense');
}

enum VariableType implements NativeEnum {
  continuous(kHighsVarTypeContinuous),
  integer(kHighsVarTypeInteger),
  semiContinuous(kHighsVarTypeSemiContinuous),
  semiInteger(kHighsVarTypeSemiInteger),
  implicitInteger(kHighsVarTypeImplicitInteger);

  @override
  final int value;

  const VariableType(this.value);

  static VariableType fromValue(int value) =>
      _enumFromValue(values, value, 'VariableType');
}

enum MatrixFormat {
  colwise(kHighsMatrixFormatColwise),
  rowwise(kHighsMatrixFormatRowwise);

  final int value;

  const MatrixFormat(this.value);
}

/// Storage format for a quadratic objective Hessian matrix `Q`.
///
/// [triangular] expects lower-triangular CSC storage (`row >= col`); any
/// upper-triangular entries are transposed and added to the lower triangle by
/// HiGHS with a warning. [square] expects a full symmetric CSC matrix, which
/// HiGHS converts to lower-triangular form internally and rejects with a
/// [HighsException] if any off-diagonal asymmetry exceeds `1e-10`.
enum HessianFormat {
  triangular(kHighsHessianFormatTriangular),
  square(kHighsHessianFormatSquare);

  final int value;

  const HessianFormat(this.value);
}

enum SolutionStatus implements NativeEnum {
  none(kHighsSolutionStatusNone),
  infeasible(kHighsSolutionStatusInfeasible),
  feasible(kHighsSolutionStatusFeasible);

  @override
  final int value;

  const SolutionStatus(this.value);

  static SolutionStatus fromValue(int value) =>
      _enumFromValue(values, value, 'SolutionStatus');
}

enum BasisStatus implements NativeEnum {
  lower(kHighsBasisStatusLower),
  basic(kHighsBasisStatusBasic),
  upper(kHighsBasisStatusUpper),
  zero(kHighsBasisStatusZero),
  nonbasic(kHighsBasisStatusNonbasic);

  @override
  final int value;

  const BasisStatus(this.value);

  static BasisStatus fromValue(int value) =>
      _enumFromValue(values, value, 'BasisStatus');
}

/// Which bound(s) of a column or row participate in an irreducible
/// inconsistent subsystem (IIS).
///
/// [free] indicates a column or row whose own bounds are not needed for the
/// conflict (for example, a column that appears with nonzero coefficients in
/// conflicting rows). [lower], [upper], and [boxed] indicate that the lower,
/// upper, or both bounds participate in the conflict.
enum IisBoundStatus implements NativeEnum {
  free(kHighsIisBoundFree),
  lower(kHighsIisBoundLower),
  upper(kHighsIisBoundUpper),
  boxed(kHighsIisBoundBoxed);

  @override
  final int value;

  const IisBoundStatus(this.value);

  static IisBoundStatus fromValue(int value) =>
      _enumFromValue(values, value, 'IisBoundStatus');
}

/// Conflict classification for a column or row returned by IIS analysis.
///
/// [notInConflict] marks an element proven not to belong to the conflict,
/// [maybeInConflict] marks an element whose conflict membership was not
/// resolved (for example under the light IIS strategy or on a time limit), and
/// [inConflict] marks an element belonging to the IIS.
enum IisStatus implements NativeEnum {
  notInConflict(kHighsIisStatusNotInConflict),
  maybeInConflict(kHighsIisStatusMaybeInConflict),
  inConflict(kHighsIisStatusInConflict);

  @override
  final int value;

  const IisStatus(this.value);

  static IisStatus fromValue(int value) =>
      _enumFromValue(values, value, 'IisStatus');
}

/// Throws an [ArgumentError] if [actual] does not equal [expected].
void checkLength(int actual, int expected, String name) {
  if (actual != expected) {
    throw ArgumentError.value(
      actual,
      name,
      'Length ($actual) must match expected dimension ($expected).',
    );
  }
}

/// Throws an [ArgumentError] if [value] is NaN.
void checkNotNaN(double value, String name) {
  if (value.isNaN) {
    throw ArgumentError.value(value, name, 'Value must not be NaN.');
  }
}

/// Throws an [ArgumentError] if any element of [list] is NaN.
void checkNoNaN(List<double> list, String name) {
  for (var i = 0; i < list.length; i++) {
    checkNotNaN(list[i], '$name[$i]');
  }
}

/// Throws an [ArgumentError] if [value] is not finite (NaN or infinite).
void checkFinite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'Value must be finite.');
  }
}

/// Throws an [ArgumentError] if any element of [list] is not finite.
void checkFiniteList(List<double> list, String name) {
  for (var i = 0; i < list.length; i++) {
    checkFinite(list[i], '$name[$i]');
  }
}

/// Throws an [ArgumentError] if [value] is NaN or positive infinity.
///
/// Negative values (including `-double.infinity`) disable the corresponding
/// feature (such as a relaxation penalty or lexicographic tolerance); finite
/// non-negative values set the active value.
void checkPenalty(double value, String name) {
  if (value.isNaN || value == double.infinity) {
    throw ArgumentError.value(
      value,
      name,
      'Value must not be NaN or positive infinity.',
    );
  }
}

/// Throws an [ArgumentError] if any element of [list] is NaN or positive
/// infinity.
void checkPenaltyList(List<double> list, String name) {
  for (var i = 0; i < list.length; i++) {
    checkPenalty(list[i], '$name[$i]');
  }
}

/// Allocates and copies [list] to native `double` array memory using
/// [allocator], returning `nullptr` when [list] is `null` or empty.
ffi.Pointer<ffi.Double> copyDoubleList(
  ffi.Allocator allocator,
  List<double>? list,
) {
  if (list == null || list.isEmpty) return ffi.nullptr;
  final ptr = allocator<ffi.Double>(list.length);
  ptr.asTypedList(list.length).setAll(0, list);
  return ptr;
}

/// Allocates a native `double` array of length [count] using [allocator],
/// returning `nullptr` when [count] is not positive.
ffi.Pointer<ffi.Double> allocDoubleList(ffi.Allocator allocator, int count) =>
    count > 0 ? allocator<ffi.Double>(count) : ffi.nullptr;

/// Allocates a native [HighsInt] array of length [count] using [allocator],
/// returning `nullptr` when [count] is not positive.
ffi.Pointer<HighsInt> allocIntList(ffi.Allocator allocator, int count) =>
    count > 0 ? allocator<HighsInt>(count) : ffi.nullptr;

/// Reads [count] native [HighsInt] values from [ptr] and decodes each via
/// [fromValue].
List<T> readEnumList<T extends NativeEnum>(
  ffi.Pointer<HighsInt> ptr,
  int count,
  T Function(int) fromValue,
) => [for (var i = 0; i < count; i++) fromValue(ptr[i])];

/// Allocates and copies a [List<int>] to native [HighsInt] array memory using
/// [allocator].
ffi.Pointer<HighsInt> copyIntList(ffi.Allocator allocator, List<int> list) {
  if (list.isEmpty) return ffi.nullptr;
  final ptr = allocator<HighsInt>(list.length);
  for (var i = 0; i < list.length; i++) {
    final v = list[i];
    checkInt32(v);
    ptr[i] = v;
  }
  return ptr;
}

/// Allocates and copies a [List<NativeEnum>] to native [HighsInt] array memory
/// using [allocator], returning `nullptr` when [list] is `null` or empty.
ffi.Pointer<HighsInt> copyEnumList(
  ffi.Allocator allocator,
  List<NativeEnum>? list,
) {
  if (list == null || list.isEmpty) return ffi.nullptr;
  final ptr = allocator<HighsInt>(list.length);
  for (var i = 0; i < list.length; i++) {
    ptr[i] = list[i].value;
  }
  return ptr;
}

/// Validates an optional incremental constraint matrix [a] against its expected
/// storage format and dimensions.
void checkAddMatrix(
  Matrix? a, {
  required MatrixFormat expectedFormat,
  required int expectedRows,
  required String expectedRowsLabel,
  required int expectedCols,
  required String expectedColsLabel,
}) {
  if (a == null) return;
  if (a.format != expectedFormat) {
    throw ArgumentError.value(
      a.format,
      'a.format',
      'Matrix format must be $expectedFormat.',
    );
  }
  if (a.rows != expectedRows) {
    throw ArgumentError.value(
      a.rows,
      'a.rows',
      'Matrix row count (${a.rows}) must equal '
          '$expectedRowsLabel ($expectedRows).',
    );
  }
  if (a.cols != expectedCols) {
    throw ArgumentError.value(
      a.cols,
      'a.cols',
      'Matrix column count (${a.cols}) must equal '
          '$expectedColsLabel ($expectedCols).',
    );
  }
}

/// Validates a quadratic objective Hessian matrix [hessian] against column
/// count [numCol].
///
/// [hessian] must use [MatrixFormat.colwise] (CSC) storage and be square. When
/// [allowSmaller] is true, `hessian.cols` may be at most [numCol]; otherwise it
/// must equal [numCol].
void checkHessian(Matrix hessian, int numCol, {bool allowSmaller = false}) {
  if (hessian.format != MatrixFormat.colwise) {
    throw ArgumentError.value(
      hessian.format,
      'hessian.format',
      'Hessian matrix must be colwise (CSC).',
    );
  }
  if (hessian.rows != hessian.cols) {
    throw ArgumentError.value(
      '${hessian.rows}x${hessian.cols}',
      'hessian',
      'Hessian matrix must be square.',
    );
  }
  if (allowSmaller) {
    if (hessian.cols > numCol) {
      throw ArgumentError.value(
        hessian.cols,
        'hessian.cols',
        'Hessian dimension must not exceed numCol ($numCol).',
      );
    }
  } else if (hessian.cols != numCol) {
    throw ArgumentError.value(
      hessian.cols,
      'hessian.cols',
      'Hessian dimension must equal numCol ($numCol).',
    );
  }
}

/// Copies an optional sparse [Matrix] into [arena], returning zero and null
/// pointers when [a] is null or empty.
(
  int nnz,
  ffi.Pointer<HighsInt> starts,
  ffi.Pointer<HighsInt> index,
  ffi.Pointer<ffi.Double> value,
)
copyOptionalMatrix(Arena arena, Matrix? a) {
  if (a == null || a.nnz == 0) {
    return (0, ffi.nullptr, ffi.nullptr, ffi.nullptr);
  }
  return (
    a.nnz,
    copyIntList(arena, a.start),
    copyIntList(arena, a.index),
    copyDoubleList(arena, a.value),
  );
}

/// Copies an optional CSC Hessian [Matrix] into [arena], sorting any column
/// whose row indices are not already strictly ascending.
///
/// HiGHS `completeHessianDiagonal` requires each lower-triangular column's
/// diagonal entry to appear first; sorting column slices avoids double-counting
/// misplaced diagonal entries from unsorted `Matrix.fromCsc` inputs.
(
  int nnz,
  ffi.Pointer<HighsInt> starts,
  ffi.Pointer<HighsInt> index,
  ffi.Pointer<ffi.Double> value,
)
copyOptionalHessian(Arena arena, Matrix? hessian) {
  if (hessian == null || hessian.nnz == 0) {
    return (0, ffi.nullptr, ffi.nullptr, ffi.nullptr);
  }
  final start = hessian.start;
  final index = hessian.index;
  final value = hessian.value;
  var sorted = true;
  for (var col = 0; col < hessian.cols && sorted; col++) {
    final begin = start[col];
    final end = start[col + 1];
    for (var k = begin + 1; k < end; k++) {
      if (index[k] <= index[k - 1]) {
        sorted = false;
        break;
      }
    }
  }
  if (sorted) return copyOptionalMatrix(arena, hessian);

  final nnz = hessian.nnz;
  final startsPtr = copyIntList(arena, start);
  final indexPtr = arena<HighsInt>(nnz);
  final valuePtr = arena<ffi.Double>(nnz);
  for (var col = 0; col < hessian.cols; col++) {
    final begin = start[col];
    final end = start[col + 1];
    final entries = [
      for (var k = begin; k < end; k++) (index: index[k], value: value[k]),
    ]..sort((a, b) => a.index.compareTo(b.index));
    for (var i = 0; i < entries.length; i++) {
      indexPtr[begin + i] = entries[i].index;
      valuePtr[begin + i] = entries[i].value;
    }
  }
  return (nnz, startsPtr, indexPtr, valuePtr);
}

/// Throws a [RangeError] if [index] is outside `[0, dim)`.
void checkIndex(int index, int dim, String name) {
  if (index < 0 || index >= dim) {
    throw RangeError.value(index, name, 'Index out of bounds [0, $dim).');
  }
}

/// Validates that all entries in [indices] lie in `[0, dim)` and no index
/// appears more than once.
void checkIndexSet(List<int> indices, int dim, String name) {
  final seen = <int>{};
  for (var i = 0; i < indices.length; i++) {
    final idx = indices[i];
    checkIndex(idx, dim, '$name[$i]');
    if (!seen.add(idx)) {
      throw ArgumentError.value(
        idx,
        '$name[$i]',
        'Duplicate index $idx in $name.',
      );
    }
  }
}

/// Validates sparse entry [indices] and [values] against dimension [dim],
/// copies them into an [Arena], and invokes [fn].
void withSparseEntry(
  List<int> indices,
  List<double> values,
  int dim,
  void Function(
    int nnz,
    ffi.Pointer<HighsInt> indexPtr,
    ffi.Pointer<ffi.Double> valuePtr,
  )
  fn,
) {
  final nnz = indices.length;
  checkLength(values.length, nnz, 'values');
  checkIndexSet(indices, dim, 'indices');
  checkFiniteList(values, 'values');
  using((arena) {
    final indexPtr = copyIntList(arena, indices);
    final valuePtr = copyDoubleList(arena, values);
    fn(nnz, indexPtr, valuePtr);
  });
}

/// Validates a set of [indices] in `[0, dim)`, copies it into an [Arena]
/// (optionally sorting a copy in ascending order when [sort] is true), and
/// invokes [fn] when non-empty.
void withIndexSet(
  List<int> indices,
  int dim,
  String name,
  void Function(Arena arena, int count, ffi.Pointer<HighsInt> setPtr) fn, {
  bool sort = false,
}) {
  checkIndexSet(indices, dim, name);
  if (indices.isEmpty) return;
  final effective = sort ? (List<int>.of(indices)..sort()) : indices;
  using((arena) {
    final setPtr = copyIntList(arena, effective);
    fn(arena, effective.length, setPtr);
  });
}

/// Validates a set of [indices] in `[0, dim)` and matching [lower]/[upper]
/// bound lists, copies them into an [Arena], and invokes [fn] when non-empty.
void withIndexSetBounds({
  required List<int> indices,
  required String indicesName,
  required int dim,
  required List<double> lower,
  required List<double> upper,
  required void Function(
    int count,
    ffi.Pointer<HighsInt> setPtr,
    ffi.Pointer<ffi.Double> lowerPtr,
    ffi.Pointer<ffi.Double> upperPtr,
  )
  fn,
}) {
  final count = indices.length;
  checkLength(lower.length, count, 'lower');
  checkLength(upper.length, count, 'upper');
  checkNoNaN(lower, 'lower');
  checkNoNaN(upper, 'upper');
  withIndexSet(indices, dim, indicesName, (arena, count, setPtr) {
    final lowerPtr = copyDoubleList(arena, lower);
    final upperPtr = copyDoubleList(arena, upper);
    fn(count, setPtr, lowerPtr, upperPtr);
  });
}

/// Validates batch bounds and an optional sparse matrix [a], copies them into
/// an [Arena], and invokes [fn].
void withBatchBoundsAndMatrix({
  required int count,
  required String countName,
  required List<double> lower,
  required List<double> upper,
  required Matrix? a,
  required MatrixFormat expectedFormat,
  required int expectedRows,
  required String expectedRowsLabel,
  required int expectedCols,
  required String expectedColsLabel,
  required void Function(
    Arena arena,
    ffi.Pointer<ffi.Double> lowerPtr,
    ffi.Pointer<ffi.Double> upperPtr,
    int nnz,
    ffi.Pointer<HighsInt> startsPtr,
    ffi.Pointer<HighsInt> indexPtr,
    ffi.Pointer<ffi.Double> valuePtr,
  )
  fn,
}) {
  checkLength(lower.length, count, 'lower');
  checkLength(upper.length, count, 'upper');
  checkInt32(count, countName);
  checkNoNaN(lower, 'lower');
  checkNoNaN(upper, 'upper');
  checkAddMatrix(
    a,
    expectedFormat: expectedFormat,
    expectedRows: expectedRows,
    expectedRowsLabel: expectedRowsLabel,
    expectedCols: expectedCols,
    expectedColsLabel: expectedColsLabel,
  );
  using((arena) {
    final lowerPtr = copyDoubleList(arena, lower);
    final upperPtr = copyDoubleList(arena, upper);
    final (nnz, startsPtr, indexPtr, valuePtr) = copyOptionalMatrix(arena, a);
    fn(arena, lowerPtr, upperPtr, nnz, startsPtr, indexPtr, valuePtr);
  });
}
