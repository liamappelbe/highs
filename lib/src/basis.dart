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

/// Immutable column and row basis status vectors for a [Solver] LP basis.
class Basis {
  /// Basis status of each column (variable).
  final List<BasisStatus> colStatus;

  /// Basis status of each row (constraint).
  final List<BasisStatus> rowStatus;

  Basis({
    required Iterable<BasisStatus> colStatus,
    required Iterable<BasisStatus> rowStatus,
  }) : colStatus = List.unmodifiable(colStatus),
       rowStatus = List.unmodifiable(rowStatus);
}
