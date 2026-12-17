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
// `lib/src/options.g.dart` directly from `HighsOptions` without linking
// `libhighs`.

#include <iostream>
#include <string>

#include "dump_common.h"
#include "lp_data/HighsOptions.h"

void HighsOptions::setLogOptions() {}
void HighsLogOptions::clear() {}

int main() {
  std::cout << kDartHeader << R"(
/// Typed accessors for HiGHS solver options.
extension type HighsOptions._(Highs _highs) {
  /// Resets all options to their default values.
  void reset() => _highs.resetOptions();
)";

  HighsOptions options;
  for (const OptionRecord* rec : options.records) {
    if (rec->advanced) continue;

    const char* dart_type = nullptr;
    const char* getter = nullptr;
    const char* setter = nullptr;
    std::string metadata;

    switch (rec->type) {
      case HighsOptionType::kBool: {
        const auto* r = static_cast<const OptionRecordBool*>(rec);
        dart_type = "bool";
        getter = "getBoolOption";
        setter = "setBoolOption";
        metadata = std::string("Default: `") +
                   (r->default_value ? "true" : "false") + "`.";
        break;
      }
      case HighsOptionType::kInt: {
        const auto* r = static_cast<const OptionRecordInt*>(rec);
        dart_type = "int";
        getter = "getIntOption";
        setter = "setIntOption";
        metadata = "Default: `" + formatInt(r->default_value) + "`. Range: `[" +
                   formatInt(r->lower_bound) + ", " +
                   formatInt(r->upper_bound) + "]`.";
        break;
      }
      case HighsOptionType::kDouble: {
        const auto* r = static_cast<const OptionRecordDouble*>(rec);
        dart_type = "double";
        getter = "getDoubleOption";
        setter = "setDoubleOption";
        metadata = "Default: `" + formatDouble(r->default_value) +
                   "`. Range: `[" + formatDouble(r->lower_bound) + ", " +
                   formatDouble(r->upper_bound) + "]`.";
        break;
      }
      case HighsOptionType::kString: {
        const auto* r = static_cast<const OptionRecordString*>(rec);
        dart_type = "String";
        getter = "getStringOption";
        setter = "setStringOption";
        metadata = "Default: `" + formatString(r->default_value) + "`.";
        break;
      }
    }

    const std::string dart_name = toCamelCase(rec->name);
    std::cout << "\n/// " << rec->description << "\n///\n"
              << "/// " << metadata << "\n"
              << dart_type << " get " << dart_name << " => _highs." << getter
              << "('" << rec->name << "');\n"
              << "set " << dart_name << "(" << dart_type << " value) => _highs."
              << setter << "('" << rec->name << "', value);\n";
  }

  std::cout << "}\n";
  return 0;
}
