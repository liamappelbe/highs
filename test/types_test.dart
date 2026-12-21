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
    });
  });

  group('Enums', () {
    test('ModelStatus round-trips and rejects invalid values', () {
      expect(ModelStatus.values, hasLength(20));
      expect(ModelStatus.notSet.value, equals(kHighsModelStatusNotset));
      _expectEnumRoundTrip(
        ModelStatus.values,
        (e) => e.value,
        ModelStatus.fromValue,
      );
    });

    test('ObjectiveSense round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        ObjectiveSense.values,
        (e) => e.value,
        ObjectiveSense.fromValue,
      );
    });

    test('VariableType round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        VariableType.values,
        (e) => e.value,
        VariableType.fromValue,
      );
    });

    test('MatrixFormat round-trips and rejects invalid values', () {
      expect(MatrixFormat.values, hasLength(2));
      expect(MatrixFormat.colwise.value, equals(kHighsMatrixFormatColwise));
      expect(MatrixFormat.rowwise.value, equals(kHighsMatrixFormatRowwise));
      _expectEnumRoundTrip(
        MatrixFormat.values,
        (e) => e.value,
        MatrixFormat.fromValue,
      );
    });

    test('HessianFormat round-trips and rejects invalid values', () {
      expect(HessianFormat.values, hasLength(2));
      expect(
        HessianFormat.triangular.value,
        equals(kHighsHessianFormatTriangular),
      );
      expect(HessianFormat.square.value, equals(kHighsHessianFormatSquare));
      _expectEnumRoundTrip(
        HessianFormat.values,
        (e) => e.value,
        HessianFormat.fromValue,
      );
    });

    test('SolutionStatus round-trips and rejects invalid values', () {
      _expectEnumRoundTrip(
        SolutionStatus.values,
        (e) => e.value,
        SolutionStatus.fromValue,
      );
    });

    test('BasisStatus round-trips and rejects invalid values', () {
      expect(BasisStatus.values, hasLength(5));
      expect(BasisStatus.lower.value, equals(kHighsBasisStatusLower));
      _expectEnumRoundTrip(
        BasisStatus.values,
        (e) => e.value,
        BasisStatus.fromValue,
      );
    });

    test('CentringStatus round-trips and rejects invalid values', () {
      expect(CentringStatus.values, hasLength(3));
      expect(CentringStatus.none.value, equals(0));
      expect(CentringStatus.failed.value, equals(1));
      expect(CentringStatus.success.value, equals(2));
      _expectEnumRoundTrip(
        CentringStatus.values,
        (e) => e.value,
        CentringStatus.fromValue,
      );
    });

    test('IisBoundStatus round-trips and rejects invalid values', () {
      expect(IisBoundStatus.values, hasLength(4));
      expect(IisBoundStatus.free.value, equals(kHighsIisBoundFree));
      expect(IisBoundStatus.boxed.value, equals(kHighsIisBoundBoxed));
      _expectEnumRoundTrip(
        IisBoundStatus.values,
        (e) => e.value,
        IisBoundStatus.fromValue,
      );
    });

    test('IisStatus round-trips and rejects invalid values', () {
      expect(IisStatus.values, hasLength(3));
      expect(
        IisStatus.notInConflict.value,
        equals(kHighsIisStatusNotInConflict),
      );
      expect(IisStatus.inConflict.value, equals(kHighsIisStatusInConflict));
      _expectEnumRoundTrip(
        IisStatus.values,
        (e) => e.value,
        IisStatus.fromValue,
      );
    });
  });
}
