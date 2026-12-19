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

import 'util.dart';

/// Immutable sparse matrix in Compressed Sparse Column (CSC) or Compressed
/// Sparse Row (CSR) format for HiGHS constraint matrices.
class Matrix {
  final int rows;
  final int cols;
  final HighsMatrixFormat format;

  /// Start offset of each column (for [HighsMatrixFormat.colwise]) or row
  /// (for [HighsMatrixFormat.rowwise]) in [index] and [value], with a trailing
  /// sentinel equal to [nnz].
  final Int32List start;

  /// Minor indices of each non-zero entry (row indices for CSC, column indices
  /// for CSR).
  final Int32List index;

  /// Values of each non-zero entry.
  final Float64List value;

  Matrix._({
    required this.rows,
    required this.cols,
    required this.format,
    required Int32List start,
    required Int32List index,
    required Float64List value,
  }) : start = start.asUnmodifiableView(),
       index = index.asUnmodifiableView(),
       value = value.asUnmodifiableView();

  /// Number of non-zero entries.
  int get nnz => value.length;

  static void _checkDimensions(int rows, int cols) {
    if (rows < 0 || cols < 0) {
      throw ArgumentError('Dimensions must be non-negative.');
    }
    checkInt32(rows, 'rows');
    checkInt32(cols, 'cols');
  }

  static void _checkFinite(double value) {
    if (!value.isFinite) {
      throw ArgumentError.value(
        value,
        'value',
        'Matrix entries must be finite.',
      );
    }
  }

  static int _majorDim(int rows, int cols, HighsMatrixFormat format) =>
      format == HighsMatrixFormat.colwise ? cols : rows;

  static Matrix _fromCompressed({
    required int rows,
    required int cols,
    required HighsMatrixFormat format,
    required List<int> pointers,
    required String pointersName,
    required List<int> indices,
    required String indicesName,
    required List<double> values,
  }) {
    _checkDimensions(rows, cols);
    final isColwise = format == HighsMatrixFormat.colwise;
    final majorDim = isColwise ? cols : rows;
    final minorDim = isColwise ? rows : cols;

    if (pointers.length != majorDim + 1) {
      throw ArgumentError.value(
        pointers.length,
        pointersName,
        'Length must be ${majorDim + 1}.',
      );
    }
    if (indices.length != values.length) {
      throw ArgumentError('$indicesName and values must have the same length.');
    }
    checkInt32(values.length, 'nnz');
    if (pointers[0] != 0) {
      throw ArgumentError.value(
        pointers[0],
        '$pointersName[0]',
        'First pointer must be 0.',
      );
    }
    for (var k = 0; k < majorDim; k++) {
      if (pointers[k] > pointers[k + 1]) {
        throw ArgumentError(
          '$pointersName must be non-decreasing '
          '($pointersName[$k]=${pointers[k]} > '
          '$pointersName[${k + 1}]=${pointers[k + 1]}).',
        );
      }
    }
    if (pointers[majorDim] != values.length) {
      throw ArgumentError.value(
        pointers[majorDim],
        '$pointersName[$majorDim]',
        'Last pointer must equal values.length (${values.length}).',
      );
    }

    final seen = <int>{};
    for (var major = 0; major < majorDim; major++) {
      seen.clear();
      final begin = pointers[major];
      final end = pointers[major + 1];
      for (var k = begin; k < end; k++) {
        final idx = indices[k];
        if (idx < 0 || idx >= minorDim) {
          throw RangeError(
            'Index $idx at $indicesName[$k] out of bounds [0, $minorDim).',
          );
        }
        if (!seen.add(idx)) {
          throw ArgumentError(
            'Duplicate index $idx in ${isColwise ? 'column' : 'row'} $major.',
          );
        }
        _checkFinite(values[k]);
      }
    }

    return Matrix._(
      rows: rows,
      cols: cols,
      format: format,
      start: Int32List.fromList(pointers),
      index: Int32List.fromList(indices),
      value: Float64List.fromList(values),
    );
  }

  /// Creates a [Matrix] directly from CSC components.
  factory Matrix.fromCsc({
    required int rows,
    required int cols,
    required List<int> colPointers,
    required List<int> rowIndices,
    required List<double> values,
  }) => _fromCompressed(
    rows: rows,
    cols: cols,
    format: HighsMatrixFormat.colwise,
    pointers: colPointers,
    pointersName: 'colPointers',
    indices: rowIndices,
    indicesName: 'rowIndices',
    values: values,
  );

  /// Creates a [Matrix] directly from CSR components.
  factory Matrix.fromCsr({
    required int rows,
    required int cols,
    required List<int> rowPointers,
    required List<int> colIndices,
    required List<double> values,
  }) => _fromCompressed(
    rows: rows,
    cols: cols,
    format: HighsMatrixFormat.rowwise,
    pointers: rowPointers,
    pointersName: 'rowPointers',
    indices: colIndices,
    indicesName: 'colIndices',
    values: values,
  );

  /// Creates a zero matrix of size [rows] x [cols].
  factory Matrix.zeros(
    int rows,
    int cols, {
    HighsMatrixFormat format = HighsMatrixFormat.colwise,
  }) {
    _checkDimensions(rows, cols);
    final majorDim = _majorDim(rows, cols, format);
    return Matrix._(
      rows: rows,
      cols: cols,
      format: format,
      start: Int32List(majorDim + 1),
      index: Int32List(0),
      value: Float64List(0),
    );
  }

  /// Creates a [Matrix] from a dense 2D list `matrix[row][col]`.
  factory Matrix.fromDense(
    List<List<double>> matrix, {
    HighsMatrixFormat format = HighsMatrixFormat.colwise,
  }) {
    final rows = matrix.length;
    final cols = rows == 0 ? 0 : matrix[0].length;
    _checkDimensions(rows, cols);
    for (var r = 1; r < rows; r++) {
      if (matrix[r].length != cols) {
        throw ArgumentError(
          'All rows in dense matrix must have the same length.',
        );
      }
    }

    final isColwise = format == HighsMatrixFormat.colwise;
    final majorDim = _majorDim(rows, cols, format);
    final minorDim = isColwise ? rows : cols;
    final start = Int32List(majorDim + 1);
    final indices = <int>[];
    final values = <double>[];

    for (var major = 0; major < majorDim; major++) {
      start[major] = indices.length;
      for (var minor = 0; minor < minorDim; minor++) {
        final val = isColwise ? matrix[minor][major] : matrix[major][minor];
        _checkFinite(val);
        if (val != 0.0) {
          indices.add(minor);
          values.add(val);
        }
      }
    }
    checkInt32(indices.length, 'nnz');
    start[majorDim] = indices.length;

    return Matrix._(
      rows: rows,
      cols: cols,
      format: format,
      start: start,
      index: Int32List.fromList(indices),
      value: Float64List.fromList(values),
    );
  }

  /// Creates a [Matrix] from sparse triplet entries `(row, col, value)`.
  ///
  /// Duplicate entries with the same coordinates are summed, and entries whose
  /// resulting value is zero are dropped.
  ///
  /// Throws [ArgumentError] if [rows] or [cols] are negative, or if any entry
  /// is not finite.
  /// Throws [RangeError] if any dimension exceeds 32-bit `HighsInt` range or
  /// any triplet coordinates are out of bounds.
  factory Matrix.fromTriplets(
    int rows,
    int cols,
    Iterable<(int row, int col, double value)> triplets, {
    HighsMatrixFormat format = HighsMatrixFormat.colwise,
  }) {
    _checkDimensions(rows, cols);

    final isColwise = format == HighsMatrixFormat.colwise;
    final majorDim = _majorDim(rows, cols, format);

    final entries = <({int major, int minor, double value})>[];
    for (final (row, col, value) in triplets) {
      if (row < 0 || row >= rows || col < 0 || col >= cols) {
        throw RangeError(
          'Index ($row, $col) out of bounds for matrix of size $rows x $cols.',
        );
      }
      _checkFinite(value);
      entries.add((
        major: isColwise ? col : row,
        minor: isColwise ? row : col,
        value: value,
      ));
    }

    entries.sort((a, b) {
      final majorCmp = a.major.compareTo(b.major);
      if (majorCmp != 0) return majorCmp;
      return a.minor.compareTo(b.minor);
    });

    final start = Int32List(majorDim + 1);
    final indices = <int>[];
    final values = <double>[];

    var major = 0;
    var i = 0;
    while (i < entries.length) {
      final curMajor = entries[i].major;
      final curMinor = entries[i].minor;
      var sum = entries[i].value;
      i++;
      while (i < entries.length &&
          entries[i].major == curMajor &&
          entries[i].minor == curMinor) {
        sum += entries[i].value;
        i++;
      }
      _checkFinite(sum);
      if (sum == 0.0) continue;
      while (major <= curMajor) {
        start[major++] = indices.length;
      }
      indices.add(curMinor);
      values.add(sum);
    }
    checkInt32(indices.length, 'nnz');
    while (major <= majorDim) {
      start[major++] = indices.length;
    }

    return Matrix._(
      rows: rows,
      cols: cols,
      format: format,
      start: start,
      index: Int32List.fromList(indices),
      value: Float64List.fromList(values),
    );
  }
}
