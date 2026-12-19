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

import 'package:highs/highs.dart';
import 'package:test/test.dart';

void main() {
  group('Basis', () {
    test('stores defensive unmodifiable copies of status lists', () {
      final cols = [BasisStatus.basic, BasisStatus.lower];
      final rows = [BasisStatus.upper];
      final basis = Basis(colStatus: cols, rowStatus: rows);

      expect(basis.colStatus, equals([BasisStatus.basic, BasisStatus.lower]));
      expect(basis.rowStatus, equals([BasisStatus.upper]));

      // Mutating caller lists does not affect the Basis snapshot.
      cols[0] = BasisStatus.nonbasic;
      rows.add(BasisStatus.zero);
      expect(basis.colStatus, equals([BasisStatus.basic, BasisStatus.lower]));
      expect(basis.rowStatus, equals([BasisStatus.upper]));

      // Returned lists are unmodifiable.
      expect(
        () => basis.colStatus[0] = BasisStatus.upper,
        throwsUnsupportedError,
      );
      expect(
        () => basis.rowStatus.add(BasisStatus.zero),
        throwsUnsupportedError,
      );
    });

    test('accepts lazy iterables without requiring a list copy', () {
      final basis = Basis(
        colStatus: [BasisStatus.basic, BasisStatus.lower].where((_) => true),
        rowStatus: [BasisStatus.upper].map((s) => s),
      );
      expect(basis.colStatus, equals([BasisStatus.basic, BasisStatus.lower]));
      expect(basis.rowStatus, equals([BasisStatus.upper]));
    });
  });
}
