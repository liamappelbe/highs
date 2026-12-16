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

Future<void> downloadFile(Uri uri, File destination) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(uri)).close();
    assert(response.statusCode == HttpStatus.ok);
    await response.pipe(destination.openWrite());
  } finally {
    client.close();
  }
}

Future<void> main(List<String> args) async {
  final packageRoot = File.fromUri(Platform.script).parent.parent;
  final thirdPartyDir = Directory.fromUri(
    packageRoot.uri.resolve('third_party/'),
  );
  final targetDir = Directory.fromUri(thirdPartyDir.uri.resolve('highs/'));

  print('Updating HiGHS source from: $highsReleaseUrl');
  print('Target directory: ${targetDir.path}');

  if (!thirdPartyDir.existsSync()) {
    thirdPartyDir.createSync(recursive: true);
  }

  if (targetDir.existsSync()) {
    print('Deleting existing ${targetDir.path}...');
    targetDir.deleteSync(recursive: true);
  }

  final tempDir = Directory.systemTemp.createTempSync('highs_download_');
  final zipFile = File.fromUri(tempDir.uri.resolve('highs.zip'));

  try {
    print('Downloading $highsReleaseUrl...');
    await downloadFile(Uri.parse(highsReleaseUrl), zipFile);

    print('Extracting ${zipFile.path}...');
    final stagingDir = thirdPartyDir.createTempSync('.highs_staging_');
    try {
      final result = await Process.run('unzip', [
        '-q',
        zipFile.path,
        '-d',
        stagingDir.path,
      ]);
      assert(result.exitCode == 0);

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

    print('HiGHS source successfully updated at ${targetDir.path}.');
  } finally {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  }
}
