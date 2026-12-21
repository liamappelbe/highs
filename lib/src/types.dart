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

import 'highs_bindings.g.dart';

/// Exception thrown when a HiGHS API call fails.
class HighsException implements Exception {
  final int status;
  final String message;

  HighsException(this.status, this.message);

  @override
  String toString() => 'HighsException: $message (status $status)';
}

T _enumFromValue<T>(
  List<T> values,
  int Function(T) valueOf,
  int value,
  String name,
) {
  for (final e in values) {
    if (valueOf(e) == value) return e;
  }
  throw ArgumentError.value(value, 'value', 'Unknown $name');
}

/// Optimization status of a HiGHS model.
enum ModelStatus {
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

  final int value;

  const ModelStatus(this.value);

  static ModelStatus fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'ModelStatus');
}

/// Direction of optimization for an objective function.
enum ObjectiveSense {
  minimize(kHighsObjSenseMinimize),
  maximize(kHighsObjSenseMaximize);

  final int value;

  const ObjectiveSense(this.value);

  static ObjectiveSense fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'ObjectiveSense');
}

/// Integrality type of a decision variable.
enum VariableType {
  continuous(kHighsVarTypeContinuous),
  integer(kHighsVarTypeInteger),
  semiContinuous(kHighsVarTypeSemiContinuous),
  semiInteger(kHighsVarTypeSemiInteger),
  implicitInteger(kHighsVarTypeImplicitInteger);

  final int value;

  const VariableType(this.value);

  static VariableType fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'VariableType');
}

/// Compressed sparse storage layout for a constraint or Hessian matrix.
enum MatrixFormat {
  colwise(kHighsMatrixFormatColwise),
  rowwise(kHighsMatrixFormatRowwise);

  final int value;

  const MatrixFormat(this.value);

  static MatrixFormat fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'MatrixFormat');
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

  static HessianFormat fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'HessianFormat');
}

/// Feasibility status of a primal or dual solution.
enum SolutionStatus {
  none(kHighsSolutionStatusNone),
  infeasible(kHighsSolutionStatusInfeasible),
  feasible(kHighsSolutionStatusFeasible);

  final int value;

  const SolutionStatus(this.value);

  static SolutionStatus fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'SolutionStatus');
}

/// Simplex basis status of a column or row.
enum BasisStatus {
  lower(kHighsBasisStatusLower),
  basic(kHighsBasisStatusBasic),
  upper(kHighsBasisStatusUpper),
  zero(kHighsBasisStatusZero),
  nonbasic(kHighsBasisStatusNonbasic);

  final int value;

  const BasisStatus(this.value);

  static BasisStatus fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'BasisStatus');
}

/// Outcome of interior-point method (IPM) analytic centring steps.
enum CentringStatus {
  none(0),
  failed(1),
  success(2);

  final int value;

  const CentringStatus(this.value);

  static CentringStatus fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'CentringStatus');
}

/// Which bound(s) of a column or row participate in an irreducible
/// inconsistent subsystem (IIS).
///
/// [free] indicates a column or row whose own bounds are not needed for the
/// conflict (for example, a column that appears with nonzero coefficients in
/// conflicting rows). [lower], [upper], and [boxed] indicate that the lower,
/// upper, or both bounds participate in the conflict.
enum IisBoundStatus {
  free(kHighsIisBoundFree),
  lower(kHighsIisBoundLower),
  upper(kHighsIisBoundUpper),
  boxed(kHighsIisBoundBoxed);

  final int value;

  const IisBoundStatus(this.value);

  static IisBoundStatus fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'IisBoundStatus');
}

/// Conflict classification for a column or row returned by IIS analysis.
///
/// [notInConflict] marks an element proven not to belong to the conflict,
/// [maybeInConflict] marks an element whose conflict membership was not
/// resolved (for example under the light IIS strategy or on a time limit), and
/// [inConflict] marks an element belonging to the IIS.
enum IisStatus {
  notInConflict(kHighsIisStatusNotInConflict),
  maybeInConflict(kHighsIisStatusMaybeInConflict),
  inConflict(kHighsIisStatusInConflict);

  final int value;

  const IisStatus(this.value);

  static IisStatus fromValue(int value) =>
      _enumFromValue(values, (e) => e.value, value, 'IisStatus');
}
