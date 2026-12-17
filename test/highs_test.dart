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
      expect(() => highs.setBoolOption('output_flag', false), throwsStateError);
      expect(() => highs.getBoolOption('output_flag'), throwsStateError);
      expect(
        () => highs.setIntOption('simplex_iteration_limit', 100),
        throwsStateError,
      );
      expect(
        () => highs.getIntOption('simplex_iteration_limit'),
        throwsStateError,
      );
      expect(() => highs.setDoubleOption('time_limit', 10.0), throwsStateError);
      expect(() => highs.getDoubleOption('time_limit'), throwsStateError);
      expect(() => highs.setStringOption('presolve', 'off'), throwsStateError);
      expect(() => highs.getStringOption('presolve'), throwsStateError);
      expect(() => highs.resetOptions(), throwsStateError);
      expect(() => highs.options.outputFlag, throwsStateError);
      expect(() => highs.options.outputFlag = false, throwsStateError);
      expect(() => highs.options.simplexIterationLimit, throwsStateError);
      expect(() => highs.options.timeLimit, throwsStateError);
      expect(() => highs.options.presolve, throwsStateError);
      expect(() => highs.options.reset(), throwsStateError);
    });

    group('options', () {
      test('round-trips bool, int, double, and string options', () {
        final highs = Highs();
        try {
          // Bool option.
          expect(highs.getBoolOption('output_flag'), isTrue);
          highs.setBoolOption('output_flag', false);
          expect(highs.getBoolOption('output_flag'), isFalse);
          highs.setBoolOption('output_flag', true);
          expect(highs.getBoolOption('output_flag'), isTrue);

          // Int option.
          highs.setIntOption('simplex_iteration_limit', 1234);
          expect(highs.getIntOption('simplex_iteration_limit'), equals(1234));

          // Double options.
          highs.setDoubleOption('time_limit', 42.5);
          expect(highs.getDoubleOption('time_limit'), equals(42.5));
          highs.setDoubleOption('mip_rel_gap', 0.05);
          expect(highs.getDoubleOption('mip_rel_gap'), equals(0.05));

          // String option.
          highs.setStringOption('presolve', 'off');
          expect(highs.getStringOption('presolve'), equals('off'));
          highs.setStringOption('presolve', 'on');
          expect(highs.getStringOption('presolve'), equals('on'));
        } finally {
          highs.dispose();
        }
      });

      test('resetOptions restores modified options to defaults', () {
        final highs = Highs();
        try {
          final defaultOutputFlag = highs.getBoolOption('output_flag');
          final defaultIterLimit = highs.getIntOption(
            'simplex_iteration_limit',
          );
          final defaultTimeLimit = highs.getDoubleOption('time_limit');
          final defaultPresolve = highs.getStringOption('presolve');

          highs.setBoolOption('output_flag', !defaultOutputFlag);
          highs.setIntOption('simplex_iteration_limit', 50);
          highs.setDoubleOption('time_limit', 12.5);
          highs.setStringOption('presolve', 'off');

          highs.resetOptions();

          expect(highs.getBoolOption('output_flag'), equals(defaultOutputFlag));
          expect(
            highs.getIntOption('simplex_iteration_limit'),
            equals(defaultIterLimit),
          );
          expect(highs.getDoubleOption('time_limit'), equals(defaultTimeLimit));
          expect(highs.getStringOption('presolve'), equals(defaultPresolve));
        } finally {
          highs.dispose();
        }
      });

      test('unknown option or invalid value throws HighsException', () {
        final highs = Highs();
        try {
          highs.setBoolOption('output_flag', false);

          expect(
            () => highs.setBoolOption('nonexistent_option', true),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.getBoolOption('nonexistent_option'),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.setIntOption('nonexistent_option', 1),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.getIntOption('nonexistent_option'),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.setDoubleOption('nonexistent_option', 1.0),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.getDoubleOption('nonexistent_option'),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.setStringOption('nonexistent_option', 'foo'),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.getStringOption('nonexistent_option'),
            throwsA(isA<HighsException>()),
          );

          // Out-of-range / invalid values.
          expect(
            () => highs.setIntOption('simplex_iteration_limit', -1),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.setDoubleOption('time_limit', -1.0),
            throwsA(isA<HighsException>()),
          );
          expect(
            () => highs.setStringOption('presolve', 'invalid_value'),
            throwsA(isA<HighsException>()),
          );
        } finally {
          highs.dispose();
        }
      });

      test('typed options round-trip bool, int, double, and string', () {
        final highs = Highs();
        try {
          final options = highs.options;

          // Bool option.
          expect(options.outputFlag, isTrue);
          options.outputFlag = false;
          expect(options.outputFlag, isFalse);
          options.outputFlag = true;
          expect(options.outputFlag, isTrue);

          // Int option.
          options.simplexIterationLimit = 1234;
          expect(options.simplexIterationLimit, equals(1234));

          // Double options.
          options.timeLimit = 42.5;
          expect(options.timeLimit, equals(42.5));
          options.mipRelGap = 0.05;
          expect(options.mipRelGap, equals(0.05));

          // String option.
          options.presolve = 'off';
          expect(options.presolve, equals('off'));
          options.presolve = 'on';
          expect(options.presolve, equals('on'));
        } finally {
          highs.dispose();
        }
      });

      test('options.reset restores modified options to defaults', () {
        final highs = Highs();
        try {
          final options = highs.options;
          final defaultOutputFlag = options.outputFlag;
          final defaultIterLimit = options.simplexIterationLimit;
          final defaultTimeLimit = options.timeLimit;
          final defaultPresolve = options.presolve;

          options.outputFlag = !defaultOutputFlag;
          options.simplexIterationLimit = 50;
          options.timeLimit = 12.5;
          options.presolve = 'off';

          options.reset();

          expect(options.outputFlag, equals(defaultOutputFlag));
          expect(options.simplexIterationLimit, equals(defaultIterLimit));
          expect(options.timeLimit, equals(defaultTimeLimit));
          expect(options.presolve, equals(defaultPresolve));
        } finally {
          highs.dispose();
        }
      });

      test('typed options reject invalid values with HighsException', () {
        final highs = Highs();
        try {
          final options = highs.options;
          options.outputFlag = false;

          expect(
            () => options.simplexIterationLimit = -1,
            throwsA(isA<HighsException>()),
          );
          expect(
            () => options.timeLimit = -1.0,
            throwsA(isA<HighsException>()),
          );
          expect(
            () => options.presolve = 'invalid',
            throwsA(isA<HighsException>()),
          );
        } finally {
          highs.dispose();
        }
      });
    });
  });
}
