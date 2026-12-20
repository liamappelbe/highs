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
  group('Iis', () {
    test('stores defensive unmodifiable copies of all fields', () {
      final colIndex = [0, 2];
      final rowIndex = [1];
      final colBound = [IisBoundStatus.lower, IisBoundStatus.boxed];
      final rowBound = [IisBoundStatus.upper];
      final colStatus = [
        IisStatus.inConflict,
        IisStatus.notInConflict,
        IisStatus.inConflict,
      ];
      final rowStatus = [IisStatus.notInConflict, IisStatus.inConflict];

      final iis = Iis(
        colIndex: colIndex,
        rowIndex: rowIndex,
        colBound: colBound,
        rowBound: rowBound,
        colStatus: colStatus,
        rowStatus: rowStatus,
      );

      // Mutating caller lists does not affect the Iis snapshot.
      colIndex[0] = 99;
      rowIndex.add(5);
      colBound[0] = IisBoundStatus.free;
      rowBound.add(IisBoundStatus.lower);
      colStatus[1] = IisStatus.maybeInConflict;
      rowStatus.add(IisStatus.inConflict);

      expect(iis.colIndex, equals([0, 2]));
      expect(iis.rowIndex, equals([1]));
      expect(
        iis.colBound,
        equals([IisBoundStatus.lower, IisBoundStatus.boxed]),
      );
      expect(iis.rowBound, equals([IisBoundStatus.upper]));
      expect(
        iis.colStatus,
        equals([
          IisStatus.inConflict,
          IisStatus.notInConflict,
          IisStatus.inConflict,
        ]),
      );
      expect(
        iis.rowStatus,
        equals([IisStatus.notInConflict, IisStatus.inConflict]),
      );

      // Returned lists are unmodifiable.
      expect(() => iis.colIndex[0] = 7, throwsUnsupportedError);
      expect(() => iis.rowIndex[0] = 7, throwsUnsupportedError);
      expect(
        () => iis.colBound[0] = IisBoundStatus.free,
        throwsUnsupportedError,
      );
      expect(
        () => iis.rowBound.add(IisBoundStatus.free),
        throwsUnsupportedError,
      );
      expect(
        () => iis.colStatus![0] = IisStatus.notInConflict,
        throwsUnsupportedError,
      );
      expect(
        () => iis.rowStatus!.add(IisStatus.notInConflict),
        throwsUnsupportedError,
      );
    });

    test('supports nullable colStatus and rowStatus', () {
      final iis = Iis(
        colIndex: [0, 1],
        rowIndex: [2],
        colBound: [IisBoundStatus.lower, IisBoundStatus.upper],
        rowBound: [IisBoundStatus.boxed],
      );

      expect(iis.colIndex, equals([0, 1]));
      expect(iis.rowIndex, equals([2]));
      expect(
        iis.colBound,
        equals([IisBoundStatus.lower, IisBoundStatus.upper]),
      );
      expect(iis.rowBound, equals([IisBoundStatus.boxed]));
      expect(iis.colStatus, isNull);
      expect(iis.rowStatus, isNull);
    });

    test('rejects mismatched index and bound lengths', () {
      expect(
        () => Iis(
          colIndex: [0, 1],
          rowIndex: const [],
          colBound: [IisBoundStatus.lower],
          rowBound: const [],
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'colBound')),
      );
      expect(
        () => Iis(
          colIndex: const [],
          rowIndex: [0],
          colBound: const [],
          rowBound: [IisBoundStatus.lower, IisBoundStatus.upper],
        ),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'rowBound')),
      );
    });
  });
}
