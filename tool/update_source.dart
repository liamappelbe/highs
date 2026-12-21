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

const String highsReleaseUrl =
    'https://github.com/ERGO-Code/HiGHS/archive/refs/tags/v1.16.1.zip';

// Files and directories inside the HiGHS archive that are not needed to build
// the C++ shared library with CMake (BUILD_SHARED_LIBS=ON,
// BUILD_SHARED_EXTRAS_LIB=OFF, ZLIB=OFF, BUILD_CXX_EXE=OFF, BUILD_TESTING=OFF,
// BUILD_EXAMPLES=OFF, FORTRAN=OFF, CSHARP=OFF, HIGHSINT64=OFF, HIPO=OFF).
const List<String> _pathsToRemove = [
  // Tests, documentation, and language bindings
  'check',
  'docs',
  'highspy',
  'highspy-extras',
  'nuget',

  // Unused third-party dependencies in extern/
  // (catch: tests, cli11: CLI executable, metis/qdldl: HIPO-only; HighsMetis.h
  // and HighsQdldl.h live directly in extern/ and are preserved.)
  'extern/catch',
  'extern/cli11',
  'extern/metis',
  'extern/qdldl',
  'extern/vcpkg.json',
  'extern/README.md',

  // Unused language bindings, GPU sources, and alternate build files in highs/
  'highs/interfaces/highs_fortran_api.f90',
  'highs/interfaces/highs_csharp_api.cs',
  'highs/pdlp/cupdlp/cuda',
  'highs/pdlp/hipdlp/pdhg.cu',
  'highs/meson.build',
  'highs/HConfig.h.meson.in',
  'highs/HConfig.h.bazel.in',
  'highs/HighsRun.md',

  // Alternate build systems (Bazel, Meson, Nix, Python, WebAssembly)
  '.bazelrc',
  'BUILD.bazel',
  'MODULE.bazel',
  'WORKSPACE',
  'meson.build',
  'meson_options.txt',
  'subprojects',
  'flake.nix',
  'flake.lock',
  '.envrc',
  'pyproject.toml',
  'build_webdemo.sh',

  // Upstream repo metadata / CI
  '.github',
  '.coin-or',
  '.clang-format',
  '.gitattributes',
  '.gitignore',
  'SECURITY.md',
];

// CMake unconditionally calls add_subdirectory(app) and
// add_subdirectory(examples) when BUILD_CXX=ON, so keep only their
// CMakeLists.txt files.
const Map<String, Set<String>> _dirsToPruneExcept = {
  'app': {'CMakeLists.txt'},
  'examples': {'CMakeLists.txt'},
};

void _pruneExtractedSource(Directory root) {
  for (final relativePath in _pathsToRemove) {
    final entityPath = root.uri.resolve(relativePath).toFilePath();
    final type = FileSystemEntity.typeSync(entityPath, followLinks: false);
    if (type == FileSystemEntityType.notFound) continue;
    if (type == FileSystemEntityType.directory) {
      Directory(entityPath).deleteSync(recursive: true);
    } else {
      File(entityPath).deleteSync();
    }
  }

  for (final MapEntry(key: relativeDir, value: keepNames)
      in _dirsToPruneExcept.entries) {
    final dir = Directory.fromUri(root.uri.resolve('$relativeDir/'));
    if (!dir.existsSync()) continue;
    for (final entry in dir.listSync(followLinks: false)) {
      final name = entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
      if (!keepNames.contains(name)) {
        entry.deleteSync(recursive: true);
      }
    }
  }
}

void _applyPatches(Directory packageRoot) {
  final patchesDir = Directory.fromUri(
    packageRoot.uri.resolve('third_party/patches/'),
  );
  if (!patchesDir.existsSync()) return;
  final patches =
      patchesDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.patch'))
          .toList()
        ..sort((a, b) {
          final aName = a.uri.pathSegments.last;
          final bName = b.uri.pathSegments.last;
          return aName.compareTo(bName);
        });
  for (final patch in patches) {
    final patchName = patch.uri.pathSegments.last;
    print('Applying patch $patchName...');
    _runOrThrow('git', [
      'apply',
      '--directory=third_party/highs',
      patch.path,
    ], workingDirectory: packageRoot.path);
  }
}

Future<void> _downloadFile(Uri uri, File destination) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(uri)).close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'Failed to download $uri: HTTP ${response.statusCode}',
        uri: uri,
      );
    }
    await response.pipe(destination.openWrite());
  } finally {
    client.close();
  }
}

Future<void> _downloadSource(Directory packageRoot) async {
  final thirdPartyDir = Directory.fromUri(
    packageRoot.uri.resolve('third_party/'),
  );
  final targetDir = Directory.fromUri(thirdPartyDir.uri.resolve('highs/'));

  print('Updating HiGHS source from: $highsReleaseUrl');
  print('Target directory: ${targetDir.path}');

  thirdPartyDir.createSync(recursive: true);

  if (targetDir.existsSync()) {
    print('Deleting existing ${targetDir.path}...');
    targetDir.deleteSync(recursive: true);
  }

  final tempDir = Directory.systemTemp.createTempSync('highs_download_');
  final zipFile = File.fromUri(tempDir.uri.resolve('highs.zip'));

  try {
    print('Downloading $highsReleaseUrl...');
    await _downloadFile(Uri.parse(highsReleaseUrl), zipFile);

    print('Extracting ${zipFile.path}...');
    final stagingDir = thirdPartyDir.createTempSync('.highs_staging_');
    try {
      _runOrThrow('unzip', ['-q', zipFile.path, '-d', stagingDir.path]);

      final subdirs = stagingDir.listSync().whereType<Directory>().toList();
      final extractedDir = subdirs.single;
      print('Pruning unneeded files...');
      _pruneExtractedSource(extractedDir);
      extractedDir.renameSync(targetDir.path);
    } finally {
      if (stagingDir.existsSync()) {
        stagingDir.deleteSync(recursive: true);
      }
    }

    _applyPatches(packageRoot);

    print('HiGHS source successfully updated at ${targetDir.path}.');
  } finally {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  }
}

/// Compiles [cppPath] against the vendored HiGHS headers, runs it, writes its
/// stdout to [outputPath], and runs `dart format` and `dart analyze`.
void _generateFromCpp({
  required Uri packageRoot,
  required String cppPath,
  required String outputPath,
  required String tempPrefix,
}) {
  final dumpCpp = File.fromUri(packageRoot.resolve(cppPath));
  final includeDirs = [
    Directory.fromUri(packageRoot.resolve('src/')),
    Directory.fromUri(packageRoot.resolve('third_party/highs/highs/')),
    Directory.fromUri(packageRoot.resolve('third_party/highs/extern/')),
  ];
  final outputFile = File.fromUri(packageRoot.resolve(outputPath));

  final tempDir = Directory.systemTemp.createTempSync(tempPrefix);
  try {
    final exeName = Platform.isWindows ? 'dump.exe' : 'dump';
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

String _runOrThrow(
  String executable,
  List<String> args, {
  String? workingDirectory,
}) {
  final result = Process.runSync(
    executable,
    args,
    workingDirectory: workingDirectory,
  );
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

void _printUsage(IOSink sink, ArgParser parser) {
  sink.writeln('Usage: dart run tool/update_source.dart [options]');
  sink.writeln(parser.usage);
}

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addFlag(
      'download',
      negatable: true,
      defaultsTo: true,
      help: 'Download and extract HiGHS source into third_party/highs/.',
    )
    ..addFlag(
      'gen-options',
      negatable: true,
      defaultsTo: true,
      help: 'Generate lib/src/options.g.dart.',
    )
    ..addFlag(
      'gen-info',
      negatable: true,
      defaultsTo: true,
      help: 'Generate lib/src/info.g.dart.',
    )
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Print this usage information.',
    );

  final ArgResults results;
  try {
    results = parser.parse(args);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    _printUsage(stderr, parser);
    exitCode = 64;
    return;
  }

  if (results.flag('help')) {
    _printUsage(stdout, parser);
    return;
  }

  final packageRoot = File.fromUri(Platform.script).parent.parent;

  if (results.flag('download')) {
    await _downloadSource(packageRoot);
  }

  if (results.flag('gen-options')) {
    _generateFromCpp(
      packageRoot: packageRoot.uri,
      cppPath: 'tool/dump_options.cpp',
      outputPath: 'lib/src/options.g.dart',
      tempPrefix: 'highs_gen_options_',
    );
  }

  if (results.flag('gen-info')) {
    _generateFromCpp(
      packageRoot: packageRoot.uri,
      cppPath: 'tool/dump_info.cpp',
      outputPath: 'lib/src/info.g.dart',
      tempPrefix: 'highs_gen_info_',
    );
  }
}
