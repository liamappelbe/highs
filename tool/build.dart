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

import 'package:args/args.dart';
import 'package:code_assets/code_assets.dart';
import 'package:highs/src/hook_helpers/cmake_build.dart';
import 'package:highs/src/hook_helpers/target_versions.dart';
import 'package:hooks/hooks.dart';

void main(List<String> args) async {
  final (os, architecture, iOSSdk) = parseArguments(args);
  await buildPrebuiltAsset(os, architecture, iOSSdk);
}

/// Builds the native asset for [os], [architecture], and optional [iOSSdk]
/// and copies the compiled dynamic library into `prebuilt/`.
Future<File> buildPrebuiltAsset(
  OS os,
  Architecture architecture,
  IOSSdk? iOSSdk, {
  Uri? packageRoot,
}) async {
  final input = createBuildInput(
    os,
    architecture,
    iOSSdk,
    packageRoot: packageRoot,
  );
  final outputBuilder = BuildOutputBuilder();
  await runBuild(input, outputBuilder);
  final output = outputBuilder.build();
  final builtAsset = output.assets.code.single;
  final builtFile = File.fromUri(builtAsset.file!);
  final fileName = targetFileName(os, architecture, iOSSdk);
  final targetFile = File.fromUri(
    input.packageRoot.resolve('prebuilt/$fileName'),
  );
  await targetFile.parent.create(recursive: true);
  return await builtFile.copy(targetFile.path);
}

(OS, Architecture, IOSSdk?) parseArguments(List<String> args) {
  final parser = ArgParser()
    ..addOption(
      'architecture',
      abbr: 'a',
      allowed: Architecture.values.map((a) => a.name),
      mandatory: true,
    )
    ..addOption(
      'os',
      abbr: 'o',
      allowed: OS.values.map((a) => a.name),
      mandatory: true,
    )
    ..addOption(
      'iossdk',
      abbr: 'i',
      allowed: IOSSdk.values.map((a) => a.type),
      help: 'Required if OS is iOS.',
    );
  final argResults = parser.parse(args);

  final os = argResults.option('os');
  final architecture = argResults.option('architecture');
  final iOSSdk = argResults.option('iossdk');
  if (os == null ||
      architecture == null ||
      (os == OS.iOS.name && iOSSdk == null)) {
    print(parser.usage);
    exit(1);
  }
  return (
    OS.fromString(os),
    Architecture.fromString(architecture),
    iOSSdk != null ? IOSSdk.fromString(iOSSdk) : null,
  );
}

BuildInput createBuildInput(
  OS os,
  Architecture architecture,
  IOSSdk? iOSSdk, {
  Uri? packageRoot,
}) {
  final defaultRoot = Platform.script.resolve('..');
  packageRoot ??= File.fromUri(defaultRoot.resolve('pubspec.yaml')).existsSync()
      ? defaultRoot
      : Directory.current.uri;
  final outputDirectoryShared = packageRoot.resolve('.dart_tool/highs/shared/');
  final outputFile = packageRoot.resolve('.dart_tool/highs/output.json');

  final inputBuilder = BuildInputBuilder()
    ..setupShared(
      packageRoot: packageRoot,
      packageName: 'highs',
      outputFile: outputFile,
      outputDirectoryShared: outputDirectoryShared,
    )
    ..config.setupBuild(linkingEnabled: false)
    ..addExtension(
      CodeAssetExtension(
        targetArchitecture: architecture,
        targetOS: os,
        linkModePreference: LinkModePreference.dynamic,
        android: os != OS.android
            ? null
            : AndroidCodeConfig(targetNdkApi: androidTargetNdkApi),
        iOS: os != OS.iOS
            ? null
            : IOSCodeConfig(
                targetSdk: iOSSdk!,
                deploymentVersion: AppleVersion(iOSTargetVersion),
              ),
        macOS: MacOSCodeConfig(
          deploymentVersion: AppleVersion(macOSTargetVersion),
        ),
      ),
    );
  return inputBuilder.build();
}
