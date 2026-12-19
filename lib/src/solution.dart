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

/// Primal and dual solution vectors from a HiGHS solve.
class HighsSolution {
  /// Primal variable values.
  final Float64List colValue;

  /// Reduced costs (dual values for columns), or `null` when no dual solution
  /// is available (for example, after solving a MIP).
  final Float64List? colDual;

  /// Primal row activity values (`A * x`).
  final Float64List rowValue;

  /// Shadow prices (dual values for rows), or `null` when no dual solution is
  /// available (for example, after solving a MIP).
  final Float64List? rowDual;

  HighsSolution({
    required this.colValue,
    this.colDual,
    required this.rowValue,
    this.rowDual,
  });
}
