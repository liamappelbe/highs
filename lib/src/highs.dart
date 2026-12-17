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

import 'package:ffi/ffi.dart';

import 'highs_bindings.g.dart';
import 'util.dart';

part 'options.g.dart';

/// High-level wrapper around a native HiGHS optimization instance.
class Highs implements ffi.Finalizable {
  static final ffi.NativeFinalizer _finalizer = ffi.NativeFinalizer(
    ffi.Native.addressOf<
      ffi.NativeFunction<ffi.Void Function(ffi.Pointer<ffi.Void>)>
    >(Highs_destroy),
  );

  ffi.Pointer<ffi.Void> _pointer;
  bool _isDisposed = false;

  /// Creates a new HiGHS solver instance.
  Highs() : _pointer = Highs_create() {
    if (_pointer == ffi.nullptr) {
      throw StateError('Failed to create HiGHS instance.');
    }
    _finalizer.attach(this, _pointer, detach: this);
  }

  /// Returns the HiGHS library version string.
  static String get version => Highs_version().cast<Utf8>().toDartString();

  void _checkNotDisposed() {
    if (_isDisposed) {
      throw StateError('Cannot use Highs after it has been disposed.');
    }
  }

  /// Whether this instance has been disposed.
  bool get isDisposed => _isDisposed;

  /// The underlying native HiGHS pointer.
  ffi.Pointer<ffi.Void> get pointer {
    _checkNotDisposed();
    return _pointer;
  }

  /// The value used by HiGHS to represent infinity.
  double get infinity => Highs_getInfinity(pointer);

  /// The elapsed wall-clock run time of this instance in seconds.
  double get runTime => Highs_getRunTime(pointer);

  /// The number of columns (variables) in the incumbent model.
  int get numCol => Highs_getNumCol(pointer);

  /// The number of rows (constraints) in the incumbent model.
  int get numRow => Highs_getNumRow(pointer);

  /// The number of nonzeros in the incumbent model's constraint matrix.
  int get numNz => Highs_getNumNz(pointer);

  /// Resets options and clears the incumbent model and solver state.
  void clear() {
    checkStatus(Highs_clear(pointer), 'Highs_clear');
  }

  /// Clears the incumbent model and its solution data, keeping options.
  void clearModel() {
    checkStatus(Highs_clearModel(pointer), 'Highs_clearModel');
  }

  /// Clears all solution data associated with the incumbent model.
  void clearSolver() {
    checkStatus(Highs_clearSolver(pointer), 'Highs_clearSolver');
  }

  /// Typed accessors for HiGHS solver options.
  HighsOptions get options => HighsOptions._(this);

  /// Sets a bool-valued option.
  void setBoolOption(String option, bool value) {
    final p = pointer;
    using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      checkStatus(
        Highs_setBoolOptionValue(p, optionPtr, value ? 1 : 0),
        'Highs_setBoolOptionValue',
      );
    });
  }

  /// Gets the current value of a bool-valued option.
  bool getBoolOption(String option) {
    final p = pointer;
    return using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<HighsInt>();
      checkStatus(
        Highs_getBoolOptionValue(p, optionPtr, valuePtr),
        'Highs_getBoolOptionValue',
      );
      return valuePtr.value != 0;
    });
  }

  /// Sets an int-valued option.
  void setIntOption(String option, int value) {
    final p = pointer;
    using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      checkStatus(
        Highs_setIntOptionValue(p, optionPtr, value),
        'Highs_setIntOptionValue',
      );
    });
  }

  /// Gets the current value of an int-valued option.
  int getIntOption(String option) {
    final p = pointer;
    return using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<HighsInt>();
      checkStatus(
        Highs_getIntOptionValue(p, optionPtr, valuePtr),
        'Highs_getIntOptionValue',
      );
      return valuePtr.value;
    });
  }

  /// Sets a double-valued option.
  void setDoubleOption(String option, double value) {
    final p = pointer;
    using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      checkStatus(
        Highs_setDoubleOptionValue(p, optionPtr, value),
        'Highs_setDoubleOptionValue',
      );
    });
  }

  /// Gets the current value of a double-valued option.
  double getDoubleOption(String option) {
    final p = pointer;
    return using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<ffi.Double>();
      checkStatus(
        Highs_getDoubleOptionValue(p, optionPtr, valuePtr),
        'Highs_getDoubleOptionValue',
      );
      return valuePtr.value;
    });
  }

  /// Sets a string-valued option.
  void setStringOption(String option, String value) {
    final p = pointer;
    using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = value.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      checkStatus(
        Highs_setStringOptionValue(p, optionPtr, valuePtr),
        'Highs_setStringOptionValue',
      );
    });
  }

  /// Gets the current value of a string-valued option.
  String getStringOption(String option) {
    final p = pointer;
    return using((arena) {
      final optionPtr = option.toNativeUtf8(allocator: arena).cast<ffi.Char>();
      final valuePtr = arena<ffi.Char>(kHighsMaximumStringLength);
      checkStatus(
        Highs_getStringOptionValue(p, optionPtr, valuePtr),
        'Highs_getStringOptionValue',
      );
      return valuePtr.cast<Utf8>().toDartString();
    });
  }

  /// Resets all options to their default values.
  void resetOptions() {
    checkStatus(Highs_resetOptions(pointer), 'Highs_resetOptions');
  }

  /// Releases native HiGHS resources.
  ///
  /// Safe to call multiple times.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _finalizer.detach(this);
    Highs_destroy(_pointer);
    _pointer = ffi.nullptr;
  }
}
