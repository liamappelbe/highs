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
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'highs_bindings.g.dart';
import 'matrix.dart';
import 'types.dart';

const int _minInt32 = -0x80000000;
const int _maxInt32 = 0x7fffffff;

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

final Type _unmodifiableFloat64ListType = Float64List(0)
    .asUnmodifiableView()
    .runtimeType;

/// Returns an unmodifiable [Float64List] view over [list], avoiding a copy
/// when [list] is already an unmodifiable [Float64List] view.
Float64List toUnmodifiableFloat64List(List<double> list) =>
    list.runtimeType == _unmodifiableFloat64ListType
    ? list as Float64List
    : Float64List.fromList(list).asUnmodifiableView();

/// Throws an [ArgumentError] if [actual] does not equal [expected].
void checkLength(
  int actual,
  int expected,
  String name, [
  String? expectedLabel,
]) {
  if (actual != expected) {
    final target = expectedLabel != null
        ? '$expectedLabel ($expected)'
        : '$expected';
    throw ArgumentError.value(
      actual,
      name,
      'Length ($actual) must match $target.',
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

/// Throws an [ArgumentError] if [value] is not finite or is negative.
void checkNonNegativeFinite(double value, String name) {
  if (!value.isFinite || value < 0.0) {
    throw ArgumentError.value(
      value,
      name,
      'Value must be finite and non-negative.',
    );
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
/// Negative values (including `-double.infinity`) disable relaxing the
/// corresponding bound; finite non-negative values set the penalty weight.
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

/// Validates [lower] and [upper] bound lists against [count] and checks for
/// NaN entries and 32-bit `HighsInt` range.
void checkBounds(
  List<double> lower,
  List<double> upper,
  int count,
  String countName,
) {
  checkLength(lower.length, count, 'lower');
  checkLength(upper.length, count, 'upper');
  checkInt32(count, countName);
  checkNoNaN(lower, 'lower');
  checkNoNaN(upper, 'upper');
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
List<T> readEnumList<T>(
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

/// Allocates and copies a list of enum values to native [HighsInt] array
/// memory using [allocator] and [valueOf], returning `nullptr` when [list] is
/// `null` or empty.
ffi.Pointer<HighsInt> copyEnumList<T>(
  ffi.Allocator allocator,
  List<T>? list,
  int Function(T) valueOf,
) {
  if (list == null || list.isEmpty) return ffi.nullptr;
  final ptr = allocator<HighsInt>(list.length);
  for (var i = 0; i < list.length; i++) {
    ptr[i] = valueOf(list[i]);
  }
  return ptr;
}

/// Validates an optional incremental constraint matrix [a] against its expected
/// storage format and dimensions.
void checkAddMatrix(
  Matrix? a, {
  required MatrixFormat expectedFormat,
  required int expectedRows,
  String? expectedRowsLabel,
  required int expectedCols,
  String? expectedColsLabel,
}) {
  if (a == null) return;
  if (a.format != expectedFormat) {
    throw ArgumentError.value(
      a.format,
      'a.format',
      'Matrix format must be $expectedFormat.',
    );
  }
  checkLength(a.rows, expectedRows, 'a.rows', expectedRowsLabel);
  checkLength(a.cols, expectedCols, 'a.cols', expectedColsLabel);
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
  } else {
    checkLength(hessian.cols, numCol, 'hessian.cols');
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
///
/// When [skipEmpty] is true and [indices] is empty, [fn] is not invoked.
void withSparseEntry(
  List<int> indices,
  List<double> values,
  int dim,
  void Function(
    int nnz,
    ffi.Pointer<HighsInt> indexPtr,
    ffi.Pointer<ffi.Double> valuePtr,
  )
  fn, {
  String indicesName = 'indices',
  bool skipEmpty = false,
}) {
  final nnz = indices.length;
  checkLength(values.length, nnz, 'values');
  checkIndexSet(indices, dim, indicesName);
  checkFiniteList(values, 'values');
  if (skipEmpty && nnz == 0) return;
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
  required int otherDim,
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
  checkBounds(lower, upper, count, countName);
  final isColwise = expectedFormat == MatrixFormat.colwise;
  checkAddMatrix(
    a,
    expectedFormat: expectedFormat,
    expectedRows: isColwise ? otherDim : count,
    expectedRowsLabel: isColwise ? 'numRow' : countName,
    expectedCols: isColwise ? count : otherDim,
    expectedColsLabel: isColwise ? countName : 'numCol',
  );
  using((arena) {
    final lowerPtr = copyDoubleList(arena, lower);
    final upperPtr = copyDoubleList(arena, upper);
    final (nnz, startsPtr, indexPtr, valuePtr) = copyOptionalMatrix(arena, a);
    fn(arena, lowerPtr, upperPtr, nnz, startsPtr, indexPtr, valuePtr);
  });
}
