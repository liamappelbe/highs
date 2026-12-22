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

import 'types.dart';
import 'util.dart';

/// Immutable sparse matrix in Compressed Sparse Column (CSC) or Compressed
/// Sparse Row (CSR) format for HiGHS constraint and Hessian matrices.
class Matrix {
  final int rows;
  final int cols;
  final MatrixFormat format;

  /// Start offset of each column (for [MatrixFormat.colwise]) or row
  /// (for [MatrixFormat.rowwise]) in [index] and [value], with a trailing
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

  static Matrix _fromCompressed({
    required int rows,
    required int cols,
    required MatrixFormat format,
    required List<int> pointers,
    required String pointersName,
    required List<int> indices,
    required String indicesName,
    required List<double> values,
  }) {
    _checkDimensions(rows, cols);
    final isColwise = format == MatrixFormat.colwise;
    final majorDim = isColwise ? cols : rows;
    final minorDim = isColwise ? rows : cols;

    checkLength(pointers.length, majorDim + 1, pointersName);
    checkLength(indices.length, values.length, indicesName);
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
        checkIndex(idx, minorDim, '$indicesName[$k]');
        if (!seen.add(idx)) {
          throw ArgumentError(
            'Duplicate index $idx in ${isColwise ? 'column' : 'row'} $major.',
          );
        }
        checkFinite(values[k], 'values[$k]');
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
    format: MatrixFormat.colwise,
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
    format: MatrixFormat.rowwise,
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
    MatrixFormat format = MatrixFormat.colwise,
  }) {
    _checkDimensions(rows, cols);
    final majorDim = format == MatrixFormat.colwise ? cols : rows;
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
    MatrixFormat format = MatrixFormat.colwise,
  }) {
    final rows = matrix.length;
    final cols = rows == 0 ? 0 : matrix[0].length;
    _checkDimensions(rows, cols);
    for (var r = 1; r < rows; r++) {
      checkLength(matrix[r].length, cols, 'matrix[$r]');
    }

    final isColwise = format == MatrixFormat.colwise;
    final majorDim = isColwise ? cols : rows;
    final minorDim = isColwise ? rows : cols;
    final start = Int32List(majorDim + 1);
    final indices = <int>[];
    final values = <double>[];

    for (var major = 0; major < majorDim; major++) {
      start[major] = indices.length;
      for (var minor = 0; minor < minorDim; minor++) {
        final row = isColwise ? minor : major;
        final col = isColwise ? major : minor;
        final val = matrix[row][col];
        checkFinite(val, 'matrix[$row][$col]');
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
    MatrixFormat format = MatrixFormat.colwise,
  }) {
    _checkDimensions(rows, cols);

    final isColwise = format == MatrixFormat.colwise;
    final majorDim = isColwise ? cols : rows;

    final entries = <({int major, int minor, double value})>[];
    for (final (row, col, value) in triplets) {
      checkIndex(row, rows, 'row');
      checkIndex(col, cols, 'col');
      checkFinite(value, 'value');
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
      checkFinite(sum, 'value');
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

class _TypedBuffer<T extends num, L extends List<T>> {
  static const int _initialCapacity = 16;

  final L Function(int) _allocate;
  L _data;
  int _length = 0;

  _TypedBuffer(this._allocate) : _data = _allocate(_initialCapacity);

  int get length => _length;

  T operator [](int index) => _data[index];

  void add(T value) {
    if (_length == _data.length) ensureCapacity(_length + 1);
    _data[_length++] = value;
  }

  void ensureCapacity(int requiredCapacity) {
    if (requiredCapacity <= _data.length) return;
    var capacity = _data.length;
    while (capacity < requiredCapacity) {
      capacity *= 2;
    }
    _data = _allocate(capacity)..setRange(0, _length, _data);
  }

  L toList() => _allocate(_length)..setRange(0, _length, _data);
}

class _CompressedMatrixBuilder {
  final MatrixFormat format;
  final int minorDim;

  final _TypedBuffer<int, Int32List> _start = _TypedBuffer(Int32List.new)
    ..add(0);
  final _TypedBuffer<int, Int32List> _index = _TypedBuffer(Int32List.new);
  final _TypedBuffer<double, Float64List> _value = _TypedBuffer(
    Float64List.new,
  );
  Set<int>? _seen;

  _CompressedMatrixBuilder(this.format, this.minorDim)
    : assert(minorDim >= 0 && minorDim <= maxInt32);

  bool get _isColwise => format == MatrixFormat.colwise;

  int get majorCount => _start.length - 1;
  int get nnz => _value.length;
  bool get _hasOpenSlice => _value.length > _start[_start.length - 1];

  bool _assertUnique(int minor) => (_seen ??= <int>{}).add(minor);

  bool _clearSeen() {
    _seen?.clear();
    return true;
  }

  void addEntry(int minor, double value) {
    assert(minor >= 0 && minor < minorDim);
    assert(value.isFinite);
    assert(_value.length < maxInt32);
    assert(_assertUnique(minor));
    _index.add(minor);
    _value.add(value);
  }

  int endSlice() {
    final sliceIndex = majorCount;
    assert(sliceIndex < maxInt32);
    _start.add(_value.length);
    assert(_clearSeen());
    return sliceIndex;
  }

  int addSlice(List<int> indices, List<double> values) {
    assert(!_hasOpenSlice);
    assert(values.length == indices.length);
    final count = indices.length;
    final sliceIndex = majorCount;
    assert(_value.length + count <= maxInt32);
    assert(sliceIndex < maxInt32);
    assert(() {
      final seen = <int>{};
      for (var i = 0; i < count; i++) {
        final idx = indices[i];
        if (idx < 0 || idx >= minorDim) return false;
        if (!seen.add(idx)) return false;
        if (!values[i].isFinite) return false;
      }
      return true;
    }());

    if (count > 0) {
      final newLength = _value.length + count;
      _index.ensureCapacity(newLength);
      _value.ensureCapacity(newLength);
      for (var i = 0; i < count; i++) {
        _index.add(indices[i]);
        _value.add(values[i]);
      }
    }

    _start.add(_value.length);
    return sliceIndex;
  }

  Matrix build() {
    assert(!_hasOpenSlice);
    return Matrix._(
      rows: _isColwise ? minorDim : majorCount,
      cols: _isColwise ? majorCount : minorDim,
      format: format,
      start: _start.toList(),
      index: _index.toList(),
      value: _value.toList(),
    );
  }
}

/// Incremental builder for a Compressed Sparse Row (CSR) [Matrix].
///
/// Entries are streamed row by row via [addEntry] followed by [endRow], or
/// appended a full row at a time via [addRow]. Explicit `0.0` values are
/// preserved, matching [Matrix.fromCsr].
///
/// Preconditions (bounds, finite values, distinct column indices per row,
/// 32-bit `HighsInt` limits, and no uncommitted entries) are checked via
/// `assert`s.
class CsrMatrixBuilder {
  final _CompressedMatrixBuilder _builder;

  /// Creates a CSR matrix builder with a fixed column count [cols].
  ///
  /// Asserts that [cols] is non-negative and fits in a signed 32-bit integer.
  CsrMatrixBuilder({required int cols})
    : _builder = _CompressedMatrixBuilder(MatrixFormat.rowwise, cols);

  /// Number of completed rows appended so far.
  int get rows => _builder.majorCount;

  /// Fixed number of columns.
  int get cols => _builder.minorDim;

  /// Number of entries appended so far, including any uncommitted entries in
  /// the current open row.
  int get nnz => _builder.nnz;

  /// Appends an entry `(col, value)` to the current open row.
  ///
  /// Explicit `0.0` values are preserved. Asserts that [col] is in `[0, cols)`,
  /// [col] has not already been added to the current row, [value] is finite,
  /// and [nnz] fits in a signed 32-bit integer.
  void addEntry(int col, double value) => _builder.addEntry(col, value);

  /// Finalizes the current open row and returns its 0-based row index.
  ///
  /// Calling [endRow] with no entries since the previous row appends an empty
  /// row. Asserts that the row count fits in a signed 32-bit integer.
  int endRow() => _builder.endSlice();

  /// Appends a complete row from [colIndices] and [values], returning its
  /// 0-based row index.
  ///
  /// Explicit `0.0` values are preserved. Asserts that there are no uncommitted
  /// entries from [addEntry], [colIndices] and [values] have equal length, all
  /// column indices are distinct and in `[0, cols)`, all values are finite, and
  /// [nnz] and [rows] fit in signed 32-bit integers.
  int addRow(List<int> colIndices, List<double> values) =>
      _builder.addSlice(colIndices, values);

  /// Builds an immutable CSR [Matrix] snapshot of the completed rows.
  ///
  /// Non-destructive: further rows may be added after calling [build] without
  /// affecting previously built matrices. Asserts that there are no uncommitted
  /// entries from [addEntry].
  Matrix build() => _builder.build();
}

/// Incremental builder for a Compressed Sparse Column (CSC) [Matrix].
///
/// Entries are streamed column by column via [addEntry] followed by [endCol],
/// or appended a full column at a time via [addCol]. Explicit `0.0` values are
/// preserved, matching [Matrix.fromCsc].
///
/// Preconditions (bounds, finite values, distinct row indices per column,
/// 32-bit `HighsInt` limits, and no uncommitted entries) are checked via
/// `assert`s.
class CscMatrixBuilder {
  final _CompressedMatrixBuilder _builder;

  /// Creates a CSC matrix builder with a fixed row count [rows].
  ///
  /// Asserts that [rows] is non-negative and fits in a signed 32-bit integer.
  CscMatrixBuilder({required int rows})
    : _builder = _CompressedMatrixBuilder(MatrixFormat.colwise, rows);

  /// Fixed number of rows.
  int get rows => _builder.minorDim;

  /// Number of completed columns appended so far.
  int get cols => _builder.majorCount;

  /// Number of entries appended so far, including any uncommitted entries in
  /// the current open column.
  int get nnz => _builder.nnz;

  /// Appends an entry `(row, value)` to the current open column.
  ///
  /// Explicit `0.0` values are preserved. Asserts that [row] is in `[0, rows)`,
  /// [row] has not already been added to the current column, [value] is finite,
  /// and [nnz] fits in a signed 32-bit integer.
  void addEntry(int row, double value) => _builder.addEntry(row, value);

  /// Finalizes the current open column and returns its 0-based column index.
  ///
  /// Calling [endCol] with no entries since the previous column appends an
  /// empty column. Asserts that the column count fits in a signed 32-bit
  /// integer.
  int endCol() => _builder.endSlice();

  /// Appends a complete column from [rowIndices] and [values], returning its
  /// 0-based column index.
  ///
  /// Explicit `0.0` values are preserved. Asserts that there are no uncommitted
  /// entries from [addEntry], [rowIndices] and [values] have equal length, all
  /// row indices are distinct and in `[0, rows)`, all values are finite, and
  /// [nnz] and [cols] fit in signed 32-bit integers.
  int addCol(List<int> rowIndices, List<double> values) =>
      _builder.addSlice(rowIndices, values);

  /// Builds an immutable CSC [Matrix] snapshot of the completed columns.
  ///
  /// Non-destructive: further columns may be added after calling [build]
  /// without affecting previously built matrices. Asserts that there are no
  /// uncommitted entries from [addEntry].
  Matrix build() => _builder.build();
}
