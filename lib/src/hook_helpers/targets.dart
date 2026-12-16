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

import 'package:code_assets/code_assets.dart';

/// A list of supported target combinations of OS, architecture, and iOS SDK.
///
/// Used to determine which assets to build and bundle.
///
/// Keep in sync with the matrix in `.github/workflows/ci.yaml`.
const supportedTargets = [
  (OS.android, Architecture.arm64, null),
  (OS.android, Architecture.x64, null),
  (OS.linux, Architecture.arm64, null),
  (OS.linux, Architecture.riscv64, null),
  (OS.linux, Architecture.x64, null),
  (OS.macOS, Architecture.arm64, null),
  (OS.macOS, Architecture.x64, null),
  (OS.iOS, Architecture.arm64, IOSSdk.iPhoneOS),
  (OS.iOS, Architecture.arm64, IOSSdk.iPhoneSimulator),
  (OS.iOS, Architecture.x64, IOSSdk.iPhoneSimulator),
  (OS.windows, Architecture.arm64, null),
  (OS.windows, Architecture.x64, null),
];
