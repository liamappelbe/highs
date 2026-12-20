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
  group('LinearObjective', () {
    Matcher throwsArg(String name) =>
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', name));

    test('uses expected defaults and stores explicit values', () {
      final defaulted = LinearObjective(weight: 1.0, coefficients: [2.0, -3.0]);
      expect(defaulted.weight, equals(1.0));
      expect(defaulted.offset, equals(0.0));
      expect(defaulted.coefficients, equals([2.0, -3.0]));
      expect(defaulted.absTolerance, equals(-1.0));
      expect(defaulted.relTolerance, equals(-1.0));
      expect(defaulted.priority, equals(0));

      final explicit = LinearObjective(
        weight: 0.0,
        offset: -4.5,
        coefficients: const [],
        absTolerance: 0.25,
        relTolerance: 0.05,
        priority: -10,
      );
      expect(explicit.weight, equals(0.0));
      expect(explicit.offset, equals(-4.5));
      expect(explicit.coefficients, isEmpty);
      expect(explicit.absTolerance, equals(0.25));
      expect(explicit.relTolerance, equals(0.05));
      expect(explicit.priority, equals(-10));
    });

    test('defensively copies and locks coefficients as unmodifiable', () {
      final callerCoeffs = [1.0, 2.0, 3.0];
      final obj = LinearObjective(weight: 1.0, coefficients: callerCoeffs);

      callerCoeffs[0] = 99.0;
      callerCoeffs.add(4.0);
      expect(obj.coefficients, equals([1.0, 2.0, 3.0]));

      expect(() => obj.coefficients[0] = 7.0, throwsUnsupportedError);
      expect(obj.coefficients, equals([1.0, 2.0, 3.0]));
    });

    test('rejects non-finite weight, offset, and coefficients', () {
      for (final bad in [double.nan, double.infinity, -double.infinity]) {
        expect(
          () => LinearObjective(weight: bad, coefficients: [1.0]),
          throwsArg('weight'),
        );
        expect(
          () => LinearObjective(weight: 1.0, offset: bad, coefficients: [1.0]),
          throwsArg('offset'),
        );
        expect(
          () => LinearObjective(weight: 1.0, coefficients: [1.0, bad]),
          throwsArg('coefficients[1]'),
        );
      }
    });

    test('validates absTolerance and relTolerance bounds', () {
      // Negative values (including -infinity) and finite >= 0 are allowed.
      final allowed = LinearObjective(
        weight: 1.0,
        coefficients: [1.0],
        absTolerance: -double.infinity,
        relTolerance: 0.0,
      );
      expect(allowed.absTolerance, equals(-double.infinity));
      expect(allowed.relTolerance, equals(0.0));

      for (final bad in [double.nan, double.infinity]) {
        expect(
          () => LinearObjective(
            weight: 1.0,
            coefficients: [1.0],
            absTolerance: bad,
          ),
          throwsArg('absTolerance'),
        );
        expect(
          () => LinearObjective(
            weight: 1.0,
            coefficients: [1.0],
            relTolerance: bad,
          ),
          throwsArg('relTolerance'),
        );
      }
    });

    test('validates 32-bit int priority bounds', () {
      final minObj = LinearObjective(
        weight: 1.0,
        coefficients: [1.0],
        priority: -0x80000000,
      );
      final maxObj = LinearObjective(
        weight: 1.0,
        coefficients: [1.0],
        priority: 0x7fffffff,
      );
      expect(minObj.priority, equals(-0x80000000));
      expect(maxObj.priority, equals(0x7fffffff));

      final throwsPriorityRange = throwsA(
        isA<RangeError>().having((e) => e.name, 'name', 'priority'),
      );
      expect(
        () => LinearObjective(
          weight: 1.0,
          coefficients: [1.0],
          priority: -0x80000001,
        ),
        throwsPriorityRange,
      );
      expect(
        () => LinearObjective(
          weight: 1.0,
          coefficients: [1.0],
          priority: 0x80000000,
        ),
        throwsPriorityRange,
      );
    });
  });
}
