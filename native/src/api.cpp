// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

#include "dopllon/core.h"

#include "common.hpp"
#include "md5.hpp"
#include "minecraft.hpp"
#include "process.hpp"

#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <exception>
#include <string>

#ifndef DOPLLON_CORE_VERSION
#define DOPLLON_CORE_VERSION "0.1.0"
#endif

namespace {

using dopllon::CoreError;
using dopllon::Json;

char* duplicate_text(const std::string& text) {
  char* copy = static_cast<char*>(std::malloc(text.size() + 1));
  if (copy == nullptr) {
    return nullptr;
  }
  std::memcpy(copy, text.data(), text.size());
  copy[text.size()] = '\0';
  return copy;
}

template <typename Function>
char* guarded_call(Function&& function) {
  try {
    return duplicate_text(dopllon::dump_json(function()));
  } catch (const CoreError& error) {
    return duplicate_text(
        dopllon::dump_json(dopllon::error_json(error.code(), error.what())));
  } catch (const std::exception& error) {
    return duplicate_text(dopllon::dump_json(
        dopllon::error_json("internal_error", error.what())));
  } catch (...) {
    return duplicate_text(dopllon::dump_json(
        dopllon::error_json("internal_error", "unknown native error")));
  }
}

Json request_from_text(const char* text) {
  if (text == nullptr || text[0] == '\0') {
    return Json::object();
  }
  return dopllon::parse_json_object(std::string(text), "request JSON");
}

std::string version_from_text(const char* text) {
  if (text == nullptr || text[0] == '\0') {
    throw CoreError("invalid_json", "version JSON is empty");
  }
  return std::string(text);
}

bool valid_offline_name(const std::string& name) {
  if (name.size() < 3 || name.size() > 16) {
    return false;
  }
  for (const char character : name) {
    const bool letter =
        (character >= 'a' && character <= 'z') ||
        (character >= 'A' && character <= 'Z');
    const bool digit = character >= '0' && character <= '9';
    if (!letter && !digit && character != '_') {
      return false;
    }
  }
  return true;
}

std::string formatted_uuid(const std::array<std::uint8_t, 16>& bytes,
                           bool compact) {
  constexpr char kHex[] = "0123456789abcdef";
  std::string result;
  result.reserve(compact ? 32 : 36);
  for (std::size_t index = 0; index < bytes.size(); ++index) {
    if (!compact && (index == 4 || index == 6 || index == 8 || index == 10)) {
      result.push_back('-');
    }
    result.push_back(kHex[bytes[index] >> 4]);
    result.push_back(kHex[bytes[index] & 0x0f]);
  }
  return result;
}

}  // namespace

extern "C" {

const char* dopllon_core_version(void) { return DOPLLON_CORE_VERSION; }

void dopllon_free(char* text) { std::free(text); }

char* dopllon_offline_account(const char* username) {
  return guarded_call([username]() {
    const std::string name =
        dopllon::trim_ascii(username == nullptr ? std::string()
                                                 : std::string(username));
    if (!valid_offline_name(name)) {
      throw CoreError(
          "invalid_username",
          "offline names must be 3-16 characters using only ASCII letters, "
          "digits, and underscores");
    }
    auto digest = dopllon::md5("OfflinePlayer:" + name);
    digest[6] = static_cast<std::uint8_t>((digest[6] & 0x0f) | 0x30);
    digest[8] = static_cast<std::uint8_t>((digest[8] & 0x3f) | 0x80);
    return Json{{"ok", true},
                {"name", name},
                {"uuid", formatted_uuid(digest, false)},
                {"compactUuid", formatted_uuid(digest, true)}};
  });
}

char* dopllon_plan_minecraft(const char* version_json,
                             const char* request_json) {
  return guarded_call([version_json, request_json]() {
    return dopllon::minecraft::plan_install(version_from_text(version_json),
                                            request_from_text(request_json));
  });
}

char* dopllon_build_minecraft_launch(const char* version_json,
                                     const char* request_json) {
  return guarded_call([version_json, request_json]() {
    return dopllon::minecraft::build_launch(version_from_text(version_json),
                                            request_from_text(request_json));
  });
}

char* dopllon_start_process(const char* request_json) {
  return guarded_call([request_json]() {
    return dopllon::start_process(request_from_text(request_json));
  });
}

int dopllon_process_alive(int64_t pid) {
  try {
    return dopllon::process_alive(pid) ? 1 : 0;
  } catch (...) {
    return 0;
  }
}

char* dopllon_publish_new_file(const char* request_json) {
  return guarded_call([request_json]() {
    return dopllon::publish_new_file(request_from_text(request_json));
  });
}

}  // extern "C"
