// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

#ifndef DOPLLON_COMMON_HPP
#define DOPLLON_COMMON_HPP

#include <algorithm>
#include <cctype>
#include <cstdint>
#include <optional>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

#include <nlohmann/json.hpp>

namespace dopllon {

using Json = nlohmann::json;

class CoreError : public std::runtime_error {
 public:
  CoreError(std::string code, const std::string& message)
      : std::runtime_error(message), code_(std::move(code)) {}

  const std::string& code() const noexcept { return code_; }

 private:
  std::string code_;
};

inline Json error_json(const std::string& code, const std::string& message) {
  return Json{{"ok", false},
              {"error", Json{{"code", code}, {"message", message}}}};
}

inline std::string dump_json(const Json& value) {
  return value.dump(-1, ' ', false, Json::error_handler_t::replace);
}

inline Json parse_json_object(const std::string& text, const char* what) {
  try {
    Json value = Json::parse(text);
    if (!value.is_object()) {
      throw CoreError("invalid_json",
                      std::string(what) + " must be a JSON object");
    }
    return value;
  } catch (const Json::parse_error& error) {
    throw CoreError("invalid_json",
                    std::string(what) + " is not valid JSON: " + error.what());
  }
}

inline std::string required_string(const Json& object, const char* key,
                                   const char* what) {
  const auto it = object.find(key);
  if (it == object.end() || it->is_null()) {
    throw CoreError("invalid_request",
                    std::string(what) + " is missing required field '" + key +
                        "'");
  }
  if (!it->is_string()) {
    throw CoreError("invalid_request",
                    std::string(what) + " field '" + key +
                        "' must be a string");
  }
  return it->get<std::string>();
}

inline std::string optional_string(const Json& object, const char* key,
                                   const std::string& fallback = {}) {
  const auto it = object.find(key);
  if (it == object.end() || it->is_null()) {
    return fallback;
  }
  if (!it->is_string()) {
    throw CoreError("invalid_request",
                    std::string("field '") + key + "' must be a string");
  }
  return it->get<std::string>();
}

inline int integer_field(const Json& object, const char* key, int fallback) {
  const auto it = object.find(key);
  if (it == object.end() || it->is_null()) {
    return fallback;
  }
  if (!it->is_number_integer()) {
    throw CoreError("invalid_request",
                    std::string("field '") + key + "' must be an integer");
  }
  return it->get<int>();
}

inline std::uint64_t unsigned_field(const Json& object, const char* key,
                                    std::uint64_t fallback) {
  const auto it = object.find(key);
  if (it == object.end() || it->is_null()) {
    return fallback;
  }
  if (!it->is_number_unsigned() && !it->is_number_integer()) {
    throw CoreError("invalid_request",
                    std::string("field '") + key +
                        "' must be a non-negative integer");
  }
  const auto value = it->get<std::int64_t>();
  if (value < 0) {
    throw CoreError("invalid_request",
                    std::string("field '") + key + "' must not be negative");
  }
  return static_cast<std::uint64_t>(value);
}

inline std::vector<std::string> optional_string_array(const Json& object,
                                                      const char* key) {
  std::vector<std::string> result;
  const auto it = object.find(key);
  if (it == object.end() || it->is_null()) {
    return result;
  }
  if (!it->is_array()) {
    throw CoreError("invalid_request",
                    std::string("field '") + key + "' must be an array");
  }
  for (const auto& entry : *it) {
    if (!entry.is_string()) {
      throw CoreError("invalid_request",
                      std::string("field '") + key +
                          "' must contain only strings");
    }
    result.push_back(entry.get<std::string>());
  }
  return result;
}

inline bool is_safe_segment(std::string_view value) {
  if (value.empty() || value == "." || value == "..") {
    return false;
  }
  for (const unsigned char character : value) {
    if (character == '/' || character == '\\' || character == ':' ||
        character < 0x20 || character == 0x7f) {
      return false;
    }
  }
  return true;
}

inline void require_safe_segment(std::string_view value, const char* what) {
  if (!is_safe_segment(value)) {
    throw CoreError("unsafe_path",
                    std::string(what) + " is not a safe path segment");
  }
}

inline bool is_safe_relative_path(std::string_view value) {
  if (value.empty() || value.front() == '/' || value.front() == '\\' ||
      value.find('\\') != std::string_view::npos ||
      value.find(':') != std::string_view::npos ||
      value.find('\0') != std::string_view::npos) {
    return false;
  }
  std::size_t start = 0;
  while (start <= value.size()) {
    const std::size_t end = value.find('/', start);
    const std::string_view part =
        value.substr(start, end == std::string_view::npos
                               ? std::string_view::npos
                               : end - start);
    if (!is_safe_segment(part)) {
      return false;
    }
    if (end == std::string_view::npos) {
      break;
    }
    start = end + 1;
  }
  return true;
}

inline void require_safe_relative_path(std::string_view value,
                                       const char* what) {
  if (!is_safe_relative_path(value)) {
    throw CoreError("unsafe_path",
                    std::string(what) + " is not a safe relative path");
  }
}

inline bool is_sha1_hex(std::string_view value) {
  if (value.size() != 40) {
    return false;
  }
  return std::all_of(value.begin(), value.end(), [](const unsigned char c) {
    return std::isxdigit(c) != 0;
  });
}

inline std::string lowercase_ascii(std::string value) {
  std::transform(value.begin(), value.end(), value.begin(),
                 [](const unsigned char c) {
                   return static_cast<char>(std::tolower(c));
                 });
  return value;
}

inline std::string trim_ascii(std::string value) {
  const auto not_space = [](const unsigned char c) {
    return std::isspace(c) == 0;
  };
  value.erase(value.begin(),
              std::find_if(value.begin(), value.end(), not_space));
  value.erase(std::find_if(value.rbegin(), value.rend(), not_space).base(),
              value.end());
  return value;
}

}  // namespace dopllon

#endif  // DOPLLON_COMMON_HPP
