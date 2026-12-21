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

/// @docImport 'solver.dart';
library;

import 'types.dart';
import 'util.dart';

/// Immutable irreducible infeasible subsystem (IIS) returned by
/// [Solver.getIis].
class Iis {
  /// 0-based indices of the columns (variables) in the IIS.
  final List<int> colIndex;

  /// 0-based indices of the rows (constraints) in the IIS.
  final List<int> rowIndex;

  /// Bound participation status of each column in [colIndex].
  ///
  /// Columns appearing with nonzero coefficients in conflicting rows may have
  /// status [IisBoundStatus.free] when their own bounds are not needed for the
  /// conflict.
  final List<IisBoundStatus> colBound;

  /// Bound participation status of each row in [rowIndex].
  final List<IisBoundStatus> rowBound;

  /// Conflict status for every column in the model (length `numCol`), or
  /// `null` when unavailable (for example, when HiGHS returns a warning).
  final List<IisStatus>? colStatus;

  /// Conflict status for every row in the model (length `numRow`), or `null`
  /// when unavailable (for example, when HiGHS returns a warning).
  final List<IisStatus>? rowStatus;

  Iis({
    required List<int> colIndex,
    required List<int> rowIndex,
    required List<IisBoundStatus> colBound,
    required List<IisBoundStatus> rowBound,
    List<IisStatus>? colStatus,
    List<IisStatus>? rowStatus,
  }) : colIndex = List.unmodifiable(colIndex),
       rowIndex = List.unmodifiable(rowIndex),
       colBound = List.unmodifiable(colBound),
       rowBound = List.unmodifiable(rowBound),
       colStatus = colStatus != null ? List.unmodifiable(colStatus) : null,
       rowStatus = rowStatus != null ? List.unmodifiable(rowStatus) : null {
    checkLength(this.colBound.length, this.colIndex.length, 'colBound');
    checkLength(this.rowBound.length, this.rowIndex.length, 'rowBound');
  }
}
