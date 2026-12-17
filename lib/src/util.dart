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

import 'highs_bindings.g.dart';

/// Exception thrown when a HiGHS API call fails.
class HighsException implements Exception {
  final int status;
  final String message;

  HighsException(this.status, [String? message])
    : message = message ?? 'HiGHS call failed';

  @override
  String toString() => 'HighsException: $message (status $status)';
}

/// Throws a [HighsException] if [status] is [kHighsStatusError].
///
/// [kHighsStatusOk] and [kHighsStatusWarning] are non-fatal and allowed.
void checkStatus(int status, [String? operation]) {
  if (status == kHighsStatusError) {
    final message = operation == null
        ? 'HiGHS call failed'
        : '$operation failed';
    throw HighsException(status, message);
  }
}

T _enumFromValue<T extends Enum>(
  List<T> values,
  int Function(T) getValue,
  int value,
  String name,
) {
  for (final e in values) {
    if (getValue(e) == value) return e;
  }
  throw ArgumentError.value(value, 'value', 'Unknown $name');
}

enum HighsStatus {
  error(kHighsStatusError),
  ok(kHighsStatusOk),
  warning(kHighsStatusWarning);

  final int value;

  const HighsStatus(this.value);

  static HighsStatus fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'HighsStatus');
}

enum HighsModelStatus {
  notset(kHighsModelStatusNotset),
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

  final int value;

  const HighsModelStatus(this.value);

  static HighsModelStatus fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'HighsModelStatus');
}

enum HighsObjSense {
  minimize(kHighsObjSenseMinimize),
  maximize(kHighsObjSenseMaximize);

  final int value;

  const HighsObjSense(this.value);

  static HighsObjSense fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'HighsObjSense');
}

enum HighsVarType {
  continuous(kHighsVarTypeContinuous),
  integer(kHighsVarTypeInteger),
  semiContinuous(kHighsVarTypeSemiContinuous),
  semiInteger(kHighsVarTypeSemiInteger),
  implicitInteger(kHighsVarTypeImplicitInteger);

  final int value;

  const HighsVarType(this.value);

  static HighsVarType fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'HighsVarType');
}

enum HighsMatrixFormat {
  colwise(kHighsMatrixFormatColwise),
  rowwise(kHighsMatrixFormatRowwise);

  final int value;

  const HighsMatrixFormat(this.value);

  static HighsMatrixFormat fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'HighsMatrixFormat');
}

enum HighsSolutionStatus {
  none(kHighsSolutionStatusNone),
  infeasible(kHighsSolutionStatusInfeasible),
  feasible(kHighsSolutionStatusFeasible);

  final int value;

  const HighsSolutionStatus(this.value);

  static HighsSolutionStatus fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'HighsSolutionStatus');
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
  for (var i = 0; i < list.length; i++) {
    ptr[i] = list[i];
  }
  return ptr;
}

/// Allocates and copies a [List<int>] to native [HighsInt] array memory using
/// [allocator].
ffi.Pointer<HighsInt> copyIntList(ffi.Allocator allocator, List<int> list) {
  if (list.isEmpty) return ffi.nullptr;
  final ptr = allocator<HighsInt>(list.length);
  for (var i = 0; i < list.length; i++) {
    ptr[i] = list[i];
  }
  return ptr;
}
