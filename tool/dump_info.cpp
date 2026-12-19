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

// Standalone helper compiled by `tool/update_source.dart` to emit
// `lib/src/info.g.dart` directly from `HighsInfo` without linking `libhighs`.

#include <iostream>
#include <string>

#include "dump_common.h"
#include "lp_data/HighsInfo.h"

int main() {
  std::cout << kDartHeader << R"(
/// Typed read-only accessors for HiGHS solver info.
extension type HighsInfo._(Highs _highs) {
)";

  HighsInfo info;
  for (const InfoRecord* rec : info.records) {
    const char* dart_type = nullptr;
    const char* getter = nullptr;

    switch (rec->type) {
      case HighsInfoType::kInt:
        dart_type = "int";
        getter = "_getIntInfo";
        break;
      case HighsInfoType::kInt64:
        dart_type = "int";
        getter = "_getInt64Info";
        break;
      case HighsInfoType::kDouble:
        dart_type = "double";
        getter = "_getDoubleInfo";
        break;
    }

    const std::string dart_name = toCamelCase(rec->name);
    const bool is_solution_status =
        rec->name == "primal_solution_status" ||
        rec->name == "dual_solution_status";
    if (is_solution_status) {
      std::cout << "\n/// " << rec->description << "\n"
                << "HighsSolutionStatus get " << dart_name
                << " => HighsSolutionStatus.fromValue(_highs." << getter
                << "('" << rec->name << "'));\n";
    } else {
      std::cout << "\n/// " << rec->description << "\n"
                << dart_type << " get " << dart_name << " => _highs." << getter
                << "('" << rec->name << "');\n";
    }
  }

  std::cout << "}\n";
  return 0;
}
