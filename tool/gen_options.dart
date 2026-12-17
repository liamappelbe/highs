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

void main() {
  final packageRoot = Platform.script.resolve('../');
  final dumpCpp = File.fromUri(packageRoot.resolve('tool/dump_options.cpp'));
  final includeDirs = [
    Directory.fromUri(packageRoot.resolve('src/')),
    Directory.fromUri(packageRoot.resolve('third_party/highs/highs/')),
    Directory.fromUri(packageRoot.resolve('third_party/highs/extern/')),
  ];
  final outputFile = File.fromUri(
    packageRoot.resolve('lib/src/options.g.dart'),
  );

  final tempDir = Directory.systemTemp.createTempSync('highs_gen_options_');
  try {
    final exeName = Platform.isWindows ? 'dump_options.exe' : 'dump_options';
    final exePath = '${tempDir.path}${Platform.pathSeparator}$exeName';
    final compiler = _findCompiler();
    final compileArgs = [
      '-std=c++11',
      '-DFFIGEN',
      for (final dir in includeDirs) '-I${dir.path}',
      dumpCpp.path,
      '-o',
      exePath,
    ];
    _runOrThrow(compiler, compileArgs);
    final generated = _runOrThrow(exePath, const []);
    outputFile.writeAsStringSync(generated);
  } finally {
    tempDir.deleteSync(recursive: true);
  }

  _runOrThrow(Platform.resolvedExecutable, ['format', outputFile.path]);
  _runOrThrow(Platform.resolvedExecutable, [
    'analyze',
    '--fatal-infos',
    outputFile.path,
  ]);
  stdout.writeln('Generated ${outputFile.path}.');
}

String _runOrThrow(String executable, List<String> args) {
  final result = Process.runSync(executable, args);
  if (result.exitCode != 0) {
    throw ProcessException(
      executable,
      args,
      '${result.stdout}${result.stderr}',
      result.exitCode,
    );
  }
  return result.stdout as String;
}

String _findCompiler() {
  for (final candidate in const ['c++', 'clang++', 'g++']) {
    try {
      final result = Process.runSync(candidate, const ['--version']);
      if (result.exitCode == 0) return candidate;
    } on ProcessException {
      // Try next compiler candidate.
    }
  }
  throw StateError('No C++ compiler found (tried c++, clang++, g++).');
}
