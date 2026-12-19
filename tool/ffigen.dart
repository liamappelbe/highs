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

import 'package:ffigen/ffigen.dart';

const String _licenseHeader = '''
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
''';

Future<void> main() async {
  final packageRoot = Platform.script.resolve('../');
  final srcDir = packageRoot.resolve('src/');
  final highsInclude = packageRoot.resolve('third_party/highs/highs/');
  final header = highsInclude.resolve('interfaces/highs_c_api.h');
  final output = packageRoot.resolve('lib/src/highs_bindings.g.dart');

  final generator = FfiGenerator(
    input: Input(
      entryPoints: [header],
      include: (headerUri) =>
          headerUri.path.contains('third_party/highs/highs/'),
      compilerOptions: [
        '-DFFIGEN',
        '-I${File.fromUri(srcDir).path}',
        '-I${File.fromUri(highsInclude).path}',
      ],
    ),
    output: Output(
      dart: DartOutput(path: output),
      style: const NativeExternalBindings(assetId: 'package:highs/highs.dart'),
      preamble: _licenseHeader,
    ),
    visitors: [
      Visitor(
        func: (node) => node.isIncluded = true,
        struct: (node) => node.isIncluded = true,
        union: (node) => node.isIncluded = true,
        enumClass: (node) {
          node.isIncluded = true;
          node.silenceWarning = true;
        },
        macroConstant: (node) {
          if (!node.originalName.startsWith('_')) {
            node.isIncluded = true;
          }
        },
        global: (node) => node.isIncluded = true,
        unnamedEnumConstant: (node) => node.isIncluded = true,
        typealias: (node) => node.isIncluded = TypealiasInclude.always,
      ),
    ],
  );

  await generator.generate();
}
