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

import 'package:highs/highs.dart';
import 'package:test/test.dart';

void main() {
  group('Solution', () {
    test('defaults empty vectors and null duals', () {
      final sol = Solution(colValue: [1.0, 2.0]);
      expect(sol.colValue, equals([1.0, 2.0]));
      expect(sol.rowValue, isEmpty);
      expect(sol.colDual, isNull);
      expect(sol.rowDual, isNull);

      final dualOnly = Solution(rowDual: [-1.0, 0.5]);
      expect(dualOnly.colValue, isEmpty);
      expect(dualOnly.rowValue, isEmpty);
      expect(dualOnly.colDual, isNull);
      expect(dualOnly.rowDual, equals([-1.0, 0.5]));
    });

    test('defensively copies mutable inputs and locks views as immutable', () {
      final colValue = [1.0, 2.0];
      final rowValue = [3.0];
      final colDual = [0.5, -0.5];
      final rowDual = [1.5];

      final sol = Solution(
        colValue: colValue,
        rowValue: rowValue,
        colDual: colDual,
        rowDual: rowDual,
      );

      colValue[0] = 99.0;
      rowValue[0] = 99.0;
      colDual[0] = 99.0;
      rowDual[0] = 99.0;

      expect(sol.colValue, equals([1.0, 2.0]));
      expect(sol.rowValue, equals([3.0]));
      expect(sol.colDual, equals([0.5, -0.5]));
      expect(sol.rowDual, equals([1.5]));

      expect(() => sol.colValue[0] = 7.0, throwsUnsupportedError);
      expect(() => sol.rowValue[0] = 7.0, throwsUnsupportedError);
      expect(() => sol.colDual![0] = 7.0, throwsUnsupportedError);
      expect(() => sol.rowDual![0] = 7.0, throwsUnsupportedError);
    });

    test('reuses existing UnmodifiableFloat64ListView without copying', () {
      final colView = Float64List.fromList([1.0, 2.0]).asUnmodifiableView();
      final rowView = Float64List.fromList([3.0]).asUnmodifiableView();
      final sol = Solution(colValue: colView, rowValue: rowView);
      expect(identical(sol.colValue, colView), isTrue);
      expect(identical(sol.rowValue, rowView), isTrue);
    });

    test('validates colDual and rowDual lengths', () {
      expect(
        () => Solution(colValue: [1.0, 2.0], colDual: [0.0]),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'colDual')),
      );
      expect(
        () => Solution(colValue: const [], colDual: [0.0]),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'colDual')),
      );
      expect(
        () => Solution(
          colValue: [1.0, 2.0],
          rowValue: [3.0, 4.0],
          rowDual: [0.0],
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'rowDual')),
      );
      // 0-row model with empty rowValue and empty rowDual is valid.
      final zeroRows = Solution(
        colValue: [1.0],
        rowValue: const [],
        colDual: [0.0],
        rowDual: const [],
      );
      expect(zeroRows.rowDual, isEmpty);
    });
  });
}
