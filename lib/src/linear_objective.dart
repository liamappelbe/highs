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

import 'dart:typed_data';

import 'util.dart';

/// Immutable linear objective function for multi-objective optimization.
///
/// Passed to `Solver.addLinearObjective` or `Solver.passLinearObjectives`.
///
/// The objective value is `offset + sum_j(coefficients[j] * x[j])`.
///
/// In blended mode (`options.blendMultiObjectives == true`, the default),
/// objectives are combined into a single weighted sum where `weight > 0`
/// minimizes, `weight < 0` maximizes, and `weight == 0.0` contributes zero;
/// [priority], [absTolerance], and [relTolerance] are ignored.
///
/// In lexicographic mode (`options.blendMultiObjectives == false`), objectives
/// are solved sequentially in descending order of [priority] (priorities must
/// be distinct). Only the sign of [weight] is used: `weight > 0` minimizes and
/// `weight <= 0` (including `0.0`) maximizes. After solving a higher-priority
/// objective to optimal value `z*`, subsequent stages constrain its value to
/// remain within [absTolerance] and/or [relTolerance] of `z*`.
///
/// Both [absTolerance] and [relTolerance] default to `-1.0` (disabled).
/// Leaving both negative disables constraining this objective in lower-priority
/// lexicographic stages; pass `absTolerance: 0.0` (or `relTolerance: 0.0`) for
/// exact lexicographic optimization.
class LinearObjective {
  /// Objective weight (blended mode) or sense indicator (lexicographic mode).
  ///
  /// In blended mode, `weight == 0.0` contributes zero to the blended sum. In
  /// lexicographic mode, `weight > 0` minimizes and `weight <= 0` (including
  /// `0.0`) maximizes.
  final double weight;

  /// Constant offset added to the linear expression.
  final double offset;

  /// Objective coefficients, one per column in the model.
  final Float64List coefficients;

  /// Maximum allowed absolute degradation from this objective's optimal value
  /// in lower-priority lexicographic stages.
  ///
  /// Negative values (default `-1.0`) disable the absolute tolerance. If both
  /// [absTolerance] and [relTolerance] are negative, this objective is not
  /// constrained in lower-priority stages; pass `0.0` for exact lexicographic
  /// optimization. When both are non-negative, HiGHS enforces the tighter
  /// bound.
  final double absTolerance;

  /// Maximum allowed relative degradation from this objective's optimal value
  /// in lower-priority lexicographic stages.
  ///
  /// Negative values (default `-1.0`) disable the relative tolerance. If both
  /// [absTolerance] and [relTolerance] are negative, this objective is not
  /// constrained in lower-priority stages; pass `0.0` for exact lexicographic
  /// optimization. When both are non-negative, HiGHS enforces the tighter
  /// bound.
  final double relTolerance;

  /// Priority in lexicographic mode; higher values are solved first.
  ///
  /// Must be distinct across all objectives when solving in lexicographic mode.
  final int priority;

  LinearObjective({
    required this.weight,
    required List<double> coefficients,
    this.offset = 0.0,
    this.absTolerance = -1.0,
    this.relTolerance = -1.0,
    this.priority = 0,
  }) : coefficients = Float64List.fromList(coefficients).asUnmodifiableView() {
    checkFinite(weight, 'weight');
    checkFinite(offset, 'offset');
    checkFiniteList(coefficients, 'coefficients');
    checkPenalty(absTolerance, 'absTolerance');
    checkPenalty(relTolerance, 'relTolerance');
    checkInt32(priority, 'priority');
  }
}
