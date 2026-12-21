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

#include <cstdlib>
#include <iostream>
#include <string>

#include "dump_common.h"
#include "lp_data/HighsOptions.h"

void HighsOptions::setLogOptions() {}
void HighsLogOptions::clear() {}

namespace {

std::string unescapeDescription(const std::string& desc) {
  std::string out;
  out.reserve(desc.size());
  for (std::size_t i = 0; i < desc.size(); ++i) {
    if (desc[i] == '\\' && i + 1 < desc.size() && desc[i + 1] == '"') {
      continue;
    }
    out.push_back(desc[i]);
  }
  return out;
}

void emitOption(const OptionRecord* rec) {
  const char* dart_type = nullptr;
  const char* getter = nullptr;
  const char* setter = nullptr;
  std::string metadata;

  switch (rec->type) {
    case HighsOptionType::kBool: {
      const auto* r = static_cast<const OptionRecordBool*>(rec);
      dart_type = "bool";
      getter = "_getBoolOption";
      setter = "_setBoolOption";
      metadata = std::string("Default: `") +
                 (r->default_value ? "true" : "false") + "`.";
      break;
    }
    case HighsOptionType::kInt: {
      const auto* r = static_cast<const OptionRecordInt*>(rec);
      dart_type = "int";
      getter = "_getIntOption";
      setter = "_setIntOption";
      metadata = "Default: `" + formatInt(r->default_value) + "`. Range: `[" +
                 formatInt(r->lower_bound) + ", " + formatInt(r->upper_bound) +
                 "]`.";
      break;
    }
    case HighsOptionType::kDouble: {
      const auto* r = static_cast<const OptionRecordDouble*>(rec);
      dart_type = "double";
      getter = "_getDoubleOption";
      setter = "_setDoubleOption";
      metadata = "Default: `" + formatDouble(r->default_value) +
                 "`. Range: `[" + formatDouble(r->lower_bound) + ", " +
                 formatDouble(r->upper_bound) + "]`.";
      break;
    }
    case HighsOptionType::kString: {
      const auto* r = static_cast<const OptionRecordString*>(rec);
      dart_type = "String";
      getter = "_getStringOption";
      setter = "_setStringOption";
      metadata = "Default: `" + formatString(r->default_value) + "`.";
      break;
    }
  }

  const std::string dart_name = toCamelCase(rec->name);
  if (!rec->advanced && (dart_name == "advanced" || dart_name == "reset")) {
    std::cerr << "Option name collision on Options: " << dart_name << "\n";
    std::exit(1);
  }
  std::cout << "\n/// " << unescapeDescription(rec->description) << "\n///\n"
            << "/// " << metadata << "\n"
            << dart_type << " get " << dart_name << " => _solver." << getter
            << "('" << rec->name << "');\n"
            << "set " << dart_name << "(" << dart_type << " value) => _solver."
            << setter << "('" << rec->name << "', value);\n";
}

}  // namespace

int main() {
  std::cout << kDartHeader << R"(
/// Typed accessors for HiGHS solver options.
///
/// String option values must not contain embedded NUL characters and their
/// UTF-8 encoding must be at most 511 bytes (`kHighsMaximumStringLength - 1`).
extension type Options._(Solver _solver) {
  /// Typed accessors for advanced HiGHS solver options.
  AdvancedOptions get advanced => AdvancedOptions._(_solver);

  /// Resets all options (including [advanced] options) to their default values.
  void reset() => _solver._resetOptions();
)";

  HighsOptions options;
  for (const OptionRecord* rec : options.records) {
    if (!rec->advanced) emitOption(rec);
  }

  std::cout << R"(}

/// Typed accessors for advanced HiGHS solver options.
///
/// String option values must not contain embedded NUL characters and their
/// UTF-8 encoding must be at most 511 bytes (`kHighsMaximumStringLength - 1`).
extension type AdvancedOptions._(Solver _solver) {
)";

  for (const OptionRecord* rec : options.records) {
    if (rec->advanced) emitOption(rec);
  }

  std::cout << "}\n";
  return 0;
}
