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

void _expectEnumRoundTrip<T extends Enum>(
  List<T> values,
  int Function(T) getValue,
  T Function(int) fromValue,
) {
  for (final e in values) {
    expect(fromValue(getValue(e)), equals(e));
  }
  expect(() => fromValue(9999), throwsArgumentError);
  expect(() => fromValue(-9999), throwsArgumentError);
}

void main() {
  group('HighsException', () {
    test('toString includes message and status', () {
      final ex = HighsException(kHighsStatusError, 'solve failed');
      expect(ex.status, equals(kHighsStatusError));
      expect(ex.message, equals('solve failed'));
      expect(ex.toString(), contains('HighsException'));
      expect(ex.toString(), contains('solve failed'));
      expect(ex.toString(), contains('$kHighsStatusError'));

      final defaultMsg = HighsException(kHighsStatusError);
      expect(defaultMsg.message, isNotEmpty);
      expect(defaultMsg.toString(), contains(defaultMsg.message));
    });
  });

  group('checkStatus', () {
    test('allows kHighsStatusOk and kHighsStatusWarning', () {
      expect(() => checkStatus(kHighsStatusOk), returnsNormally);
      expect(() => checkStatus(kHighsStatusWarning), returnsNormally);
      expect(() => checkStatus(kHighsStatusOk, 'Highs_run'), returnsNormally);
      expect(
        () => checkStatus(kHighsStatusWarning, 'Highs_run'),
        returnsNormally,
      );
    });

    test('throws HighsException on kHighsStatusError', () {
      expect(
        () => checkStatus(kHighsStatusError),
        throwsA(
          isA<HighsException>().having(
            (e) => e.status,
            'status',
            kHighsStatusError,
          ),
        ),
      );
      expect(
        () => checkStatus(kHighsStatusError, 'Highs_run'),
        throwsA(
          isA<HighsException>()
              .having((e) => e.status, 'status', kHighsStatusError)
              .having((e) => e.message, 'message', contains('Highs_run')),
        ),
      );
    });
  });

  group('Enums', () {
    test('HighsStatus round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        HighsStatus.values,
        (e) => e.value,
        HighsStatus.fromValue,
      );
    });

    test('HighsModelStatus round-trips and rejects invalid values', () {
      expect(HighsModelStatus.values, hasLength(20));
      _expectEnumRoundTrip(
        HighsModelStatus.values,
        (e) => e.value,
        HighsModelStatus.fromValue,
      );
    });

    test('HighsObjSense round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        HighsObjSense.values,
        (e) => e.value,
        HighsObjSense.fromValue,
      );
    });

    test('HighsVarType round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        HighsVarType.values,
        (e) => e.value,
        HighsVarType.fromValue,
      );
    });

    test('HighsMatrixFormat round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        HighsMatrixFormat.values,
        (e) => e.value,
        HighsMatrixFormat.fromValue,
      );
    });

    test('HighsSolutionStatus round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        HighsSolutionStatus.values,
        (e) => e.value,
        HighsSolutionStatus.fromValue,
      );
    });
  });
}
