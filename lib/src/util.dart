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
/// Throws an [ArgumentError] if [value] contains an embedded NUL character
/// (`\u0000`) or if [maxBytes] is provided and the UTF-8 encoding exceeds
/// [maxBytes] bytes.
ffi.Pointer<ffi.Char> toNativeCString(
  Arena arena,
  String value, {
  String? name,
  int? maxBytes,
}) {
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

abstract interface class _NativeEnum {
  int get value;
}

T _enumFromValue<T extends _NativeEnum>(
  List<T> values,
  int value,
  String name,
) {
  for (final e in values) {
    if (e.value == value) return e;
  }
  throw ArgumentError.value(value, 'value', 'Unknown $name');
}

enum HighsModelStatus implements _NativeEnum {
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

  const HighsModelStatus(this.value);

  static HighsModelStatus fromValue(int value) =>
      _enumFromValue(values, value, 'HighsModelStatus');
}

enum HighsObjSense {
  minimize(kHighsObjSenseMinimize),
  maximize(kHighsObjSenseMaximize);

  final int value;

  const HighsObjSense(this.value);
}

enum HighsVarType {
  continuous(kHighsVarTypeContinuous),
  integer(kHighsVarTypeInteger),
  semiContinuous(kHighsVarTypeSemiContinuous),
  semiInteger(kHighsVarTypeSemiInteger),
  implicitInteger(kHighsVarTypeImplicitInteger);

  final int value;

  const HighsVarType(this.value);
}

enum HighsMatrixFormat {
  colwise(kHighsMatrixFormatColwise),
  rowwise(kHighsMatrixFormatRowwise);

  final int value;

  const HighsMatrixFormat(this.value);
}

enum HighsSolutionStatus implements _NativeEnum {
  none(kHighsSolutionStatusNone),
  infeasible(kHighsSolutionStatusInfeasible),
  feasible(kHighsSolutionStatusFeasible);

  @override
  final int value;

  const HighsSolutionStatus(this.value);

  static HighsSolutionStatus fromValue(int value) =>
      _enumFromValue(values, value, 'HighsSolutionStatus');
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

/// Allocates and copies a [List<double>] to native `double` array memory using
/// [allocator].
ffi.Pointer<ffi.Double> copyDoubleList(
  ffi.Allocator allocator,
  List<double> list,
) {
  if (list.isEmpty) return ffi.nullptr;
  final ptr = allocator<ffi.Double>(list.length);
  ptr.asTypedList(list.length).setAll(0, list);
  return ptr;
}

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
