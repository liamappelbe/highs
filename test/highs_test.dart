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

import 'package:highs/highs.dart';
import 'package:test/test.dart';

void main() {
  group('Highs', () {
    test('version returns expected HiGHS version', () {
      expect(Highs.version, equals('1.16.1'));
    });

    test('lifecycle and initial state', () {
      final highs = Highs();
      try {
        expect(highs.isDisposed, isFalse);
        expect(highs.pointer, isNot(equals(ffi.nullptr)));
        expect(highs.infinity, equals(double.infinity));
        expect(highs.infinity, greaterThan(0));
        expect(highs.runTime, greaterThanOrEqualTo(0));
        expect(highs.numCol, equals(0));
        expect(highs.numRow, equals(0));
        expect(highs.numNz, equals(0));

        highs.clear();
        highs.clearModel();
        highs.clearSolver();
      } finally {
        highs.dispose();
      }
      expect(highs.isDisposed, isTrue);
    });

    test('dispose is idempotent and prevents use after free', () {
      final highs = Highs();
      expect(highs.isDisposed, isFalse);

      highs.dispose();
      expect(highs.isDisposed, isTrue);

      // Safe to dispose multiple times.
      highs.dispose();
      expect(highs.isDisposed, isTrue);

      expect(() => highs.pointer, throwsStateError);
      expect(() => highs.clear(), throwsStateError);
      expect(() => highs.clearModel(), throwsStateError);
      expect(() => highs.clearSolver(), throwsStateError);
      expect(() => highs.infinity, throwsStateError);
      expect(() => highs.runTime, throwsStateError);
      expect(() => highs.numCol, throwsStateError);
      expect(() => highs.numRow, throwsStateError);
      expect(() => highs.numNz, throwsStateError);
    });
  });
}
