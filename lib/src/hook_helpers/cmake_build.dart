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

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:logging/logging.dart';
import 'package:native_toolchain_cmake/native_toolchain_cmake.dart';

final _dylibPattern = RegExp(r'^(lib)?highs(\.\d+)*\.(dll|so(\.\d+)*|dylib)$');

/// Builds the HiGHS C++ library using CMake.
Future<void> runBuild(BuildInput input, BuildOutputBuilder output) async {
  final packageName = input.packageName;
  final codeConfig = input.config.code;
  final targetName = createTargetName(
    codeConfig.targetOS,
    codeConfig.targetArchitecture,
    iOSSdkFor(codeConfig),
  );
  final sourceDir = input.packageRoot.resolve('third_party/highs/');
  final buildDir = input.outputDirectory.resolve('$targetName/');
  final installDir = buildDir.resolve('install/');

  final installDirectory = Directory.fromUri(installDir);
  if (installDirectory.existsSync()) {
    installDirectory.deleteSync(recursive: true);
  }

  output.dependencies.addAll(
    Directory.fromUri(sourceDir)
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .map((f) => f.uri),
  );

  final logger = Logger.detached('')
    ..level = Level.ALL
    ..onRecord.listen((record) => print(record.message));

  final stripTarget =
      codeConfig.targetOS == OS.android || codeConfig.targetOS == OS.linux;
  final builder = CMakeBuilder.create(
    name: packageName,
    sourceDir: sourceDir,
    outDir: buildDir,
    defines: {
      'BUILD_SHARED_LIBS': 'ON',
      'BUILD_SHARED_EXTRAS_LIB': 'OFF',
      'ZLIB': 'OFF',
      'BUILD_CXX_EXE': 'OFF',
      'BUILD_TESTING': 'OFF',
      'BUILD_EXAMPLES': 'OFF',
      'FORTRAN': 'OFF',
      'CSHARP': 'OFF',
      'HIGHSINT64': 'OFF',
      'HIPO': 'OFF',
      'CMAKE_INSTALL_PREFIX': installDir.toFilePath(),
      'CMAKE_WINDOWS_EXPORT_ALL_SYMBOLS': 'ON',
      if (codeConfig.targetOS == OS.android)
        'ANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES': 'ON',
    },
    targets: [if (stripTarget) 'install/strip' else 'install'],
    logger: logger,
  );

  await builder.run(input: input, output: output, logger: logger);

  final dylibFiles = installDirectory
      .listSync(recursive: true, followLinks: false)
      .whereType<File>()
      .where((f) => _dylibPattern.hasMatch(f.uri.pathSegments.last))
      .toList();
  if (dylibFiles.length != 1) {
    throw StateError(
      'Expected exactly one HiGHS shared library in ${installDirectory.path}, '
      'found ${dylibFiles.map((f) => f.path).toList()}.',
    );
  }

  output.assets.code.add(
    CodeAsset(
      package: packageName,
      name: '$packageName.dart',
      linkMode: DynamicLoadingBundled(),
      file: dylibFiles.single.uri,
    ),
  );
}

/// Returns the target [IOSSdk] for [codeConfig] when targeting iOS, or `null`.
IOSSdk? iOSSdkFor(CodeConfig codeConfig) =>
    codeConfig.targetOS == OS.iOS ? codeConfig.iOS.targetSdk : null;

/// Creates a target name based on the OS, architecture, and iOS SDK.
///
/// For example, `highs_ios_arm64_iphonesimulator` or `highs_windows_x64`.
String createTargetName(
  OS targetOS,
  Architecture targetArchitecture,
  IOSSdk? iOSSdk,
) {
  var targetName = 'highs_${targetOS.name}_${targetArchitecture.name}';
  if (iOSSdk != null) {
    targetName += '_${iOSSdk.type}';
  }
  return targetName;
}

/// Returns the dynamic library file name for the given target.
String targetFileName(
  OS targetOS,
  Architecture targetArchitecture,
  IOSSdk? iOSSdk,
) => targetOS.dylibFileName(
  createTargetName(targetOS, targetArchitecture, iOSSdk),
);

/// Returns the `prebuilt/` asset [Uri] for the given target.
Uri prebuiltAssetUri(
  Uri packageRoot,
  OS targetOS,
  Architecture targetArchitecture,
  IOSSdk? iOSSdk,
) => packageRoot.resolve(
  'prebuilt/${targetFileName(targetOS, targetArchitecture, iOSSdk)}',
);
