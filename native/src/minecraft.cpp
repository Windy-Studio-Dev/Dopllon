// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

#include "minecraft.hpp"

#include <algorithm>
#include <cctype>
#include <cstdint>
#include <map>
#include <optional>
#include <regex>
#include <set>
#include <sstream>
#include <string>
#include <string_view>
#include <vector>

#ifndef DOPLLON_CORE_VERSION
#define DOPLLON_CORE_VERSION "0.1.0"
#endif

namespace dopllon::minecraft {
namespace {

constexpr const char* kLibrariesBase = "https://libraries.minecraft.net/";
constexpr const char* kResourcesBase = "https://resources.download.minecraft.net";

struct Download {
  std::string kind;
  std::string path;
  std::string url;
  std::string sha1;
  std::uint64_t size = 0;
};

struct NativeExtract {
  std::string jarPath;
  std::vector<std::string> excludes;
};

struct LibraryEntry {
  Download download;
  bool classpath = false;
  std::optional<NativeExtract> native;
};

struct ResolvedVersion {
  std::string id;
  std::string type;
  std::string mainClass;
  int javaMajor = 8;
  Download client;
  std::string assetIndexId;
  Download assetIndex;
  std::vector<LibraryEntry> libraries;
  std::optional<Download> logging;
  std::string loggingArgument;
};

std::string normalize_arch(std::string arch) {
  arch = lowercase_ascii(std::move(arch));
  if (arch == "amd64" || arch == "x86_64" || arch == "x64") {
    return "x64";
  }
  if (arch == "i386" || arch == "i686" || arch == "ia32" ||
      arch == "x86") {
    return "x86";
  }
  if (arch == "aarch64" || arch == "arm64") {
    return "arm64";
  }
  if (arch == "arm" || arch == "arm32") {
    return "arm";
  }
  return arch;
}

bool is_supported_os(const std::string& name) {
  return name == "windows" || name == "linux" || name == "osx";
}

OsTarget host_os() {
  OsTarget result;
#if defined(_WIN32)
  result.name = "windows";
  result.version = "10.0";
#  if defined(_M_ARM64) || defined(__aarch64__)
  result.arch = "arm64";
#  elif defined(_M_X64) || defined(__x86_64__)
  result.arch = "x64";
#  else
  result.arch = "x86";
#  endif
#elif defined(__APPLE__)
  result.name = "osx";
  result.version = "0";
#  if defined(__aarch64__) || defined(__arm64__)
  result.arch = "arm64";
#  elif defined(__x86_64__)
  result.arch = "x64";
#  else
  result.arch = "x86";
#  endif
#elif defined(__linux__)
  result.name = "linux";
  result.version = "0";
#  if defined(__aarch64__)
  result.arch = "arm64";
#  elif defined(__x86_64__)
  result.arch = "x64";
#  else
  result.arch = "x86";
#  endif
#else
  result.name = "windows";
  result.version = "0";
  result.arch = "x86";
#endif
  return result;
}

Context parse_context(const Json& request) {
  Context context;
  context.os = host_os();

  const auto osIt = request.find("os");
  if (osIt != request.end() && !osIt->is_null()) {
    if (!osIt->is_object()) {
      throw CoreError("invalid_request", "field 'os' must be an object");
    }
    const std::string name =
        lowercase_ascii(optional_string(*osIt, "name", context.os.name));
    if (!is_supported_os(name)) {
      throw CoreError("invalid_request",
                      "field 'os.name' must be windows, linux, or osx");
    }
    context.os.name = name;
    context.os.version =
        optional_string(*osIt, "version", context.os.version);
    context.os.arch =
        normalize_arch(optional_string(*osIt, "arch", context.os.arch));
    if (context.os.arch.empty()) {
      throw CoreError("invalid_request", "field 'os.arch' must not be empty");
    }
  }

  const auto featuresIt = request.find("features");
  if (featuresIt != request.end() && !featuresIt->is_null()) {
    if (!featuresIt->is_object()) {
      throw CoreError("invalid_request", "field 'features' must be an object");
    }
    for (const auto& [key, value] : featuresIt->items()) {
      if (!value.is_boolean()) {
        throw CoreError("invalid_request",
                        "each entry in 'features' must be a boolean");
      }
      context.features[key] = value.get<bool>();
    }
  }
  return context;
}

bool feature_enabled(const Context& context, const std::string& key) {
  const auto it = context.features.find(key);
  return it != context.features.end() && it->second;
}

bool rule_matches(const Json& rule, const Context& context) {
  if (!rule.is_object()) {
    throw CoreError("invalid_version", "a rules entry must be an object");
  }

  const auto osIt = rule.find("os");
  if (osIt != rule.end() && !osIt->is_null()) {
    if (!osIt->is_object()) {
      throw CoreError("invalid_version", "rule.os must be an object");
    }
    const std::string name = optional_string(*osIt, "name");
    if (!name.empty() && name != context.os.name) {
      return false;
    }
    const std::string arch =
        normalize_arch(optional_string(*osIt, "arch"));
    if (!arch.empty() && arch != context.os.arch) {
      return false;
    }
    const std::string versionPattern = optional_string(*osIt, "version");
    if (!versionPattern.empty()) {
      try {
        const std::regex pattern(versionPattern);
        if (!std::regex_search(context.os.version, pattern)) {
          return false;
        }
      } catch (const std::regex_error&) {
        throw CoreError("invalid_version",
                        "rule.os.version is not a valid regular expression");
      }
    }
  }

  const auto featuresIt = rule.find("features");
  if (featuresIt != rule.end() && !featuresIt->is_null()) {
    if (!featuresIt->is_object()) {
      throw CoreError("invalid_version", "rule.features must be an object");
    }
    for (const auto& [key, expected] : featuresIt->items()) {
      if (!expected.is_boolean()) {
        throw CoreError("invalid_version",
                        "rule.features entries must be booleans");
      }
      if (feature_enabled(context, key) != expected.get<bool>()) {
        return false;
      }
    }
  }
  return true;
}

bool rules_allow(const Json* rules, const Context& context) {
  if (rules == nullptr || rules->is_null()) {
    return true;
  }
  if (!rules->is_array()) {
    throw CoreError("invalid_version", "rules must be an array");
  }
  if (rules->empty()) {
    return true;
  }

  bool allowed = false;
  for (const auto& rule : *rules) {
    if (!rule.is_object()) {
      throw CoreError("invalid_version", "a rules entry must be an object");
    }
    const std::string action = required_string(rule, "action", "rule");
    if (action != "allow" && action != "disallow") {
      throw CoreError("invalid_version",
                      "rule.action must be 'allow' or 'disallow'");
    }
    if (rule_matches(rule, context)) {
      allowed = action == "allow";
    }
  }
  return allowed;
}

bool library_allowed(const Json& library, const Context& context) {
  const auto rulesIt = library.find("rules");
  return rules_allow(rulesIt == library.end() ? nullptr : &*rulesIt, context);
}

std::uint64_t download_size(const Json& object) {
  return unsigned_field(object, "size", 0);
}

Download parse_download(const Json& object, const std::string& relative_path,
                        const std::string& kind,
                        const std::string& fallback_library_path = {}) {
  if (!object.is_object()) {
    throw CoreError("invalid_version", "a download entry must be an object");
  }
  std::string url = optional_string(object, "url");
  if (url.empty() && !fallback_library_path.empty()) {
    url = std::string(kLibrariesBase) + fallback_library_path;
  }
  if (url.empty()) {
    throw CoreError("invalid_version",
                    "download '" + relative_path + "' has no URL");
  }
  std::string sha1 = lowercase_ascii(optional_string(object, "sha1"));
  if (!is_sha1_hex(sha1)) {
    throw CoreError("invalid_version",
                    "download '" + relative_path +
                        "' must carry a 40-character SHA-1 checksum");
  }
  return Download{kind, relative_path, url, sha1, download_size(object)};
}

Json download_json(const Download& download) {
  return Json{{"kind", download.kind},
              {"path", download.path},
              {"url", download.url},
              {"sha1", download.sha1},
              {"size", download.size}};
}

std::string strip_libraries_prefix(const std::string& path) {
  constexpr std::string_view prefix = "libraries/";
  if (path.rfind(prefix, 0) == 0) {
    return path.substr(prefix.size());
  }
  return path;
}

std::vector<std::string> extraction_excludes(const Json& library) {
  const auto extractIt = library.find("extract");
  if (extractIt == library.end() || extractIt->is_null()) {
    return {"META-INF/"};
  }
  if (!extractIt->is_object()) {
    throw CoreError("invalid_version", "library.extract must be an object");
  }
  return optional_string_array(*extractIt, "exclude");
}

void replace_all(std::string& value, std::string_view needle,
                 std::string_view replacement) {
  if (needle.empty()) {
    return;
  }
  std::size_t position = 0;
  while ((position = value.find(needle, position)) != std::string::npos) {
    value.replace(position, needle.size(), replacement);
    position += replacement.size();
  }
}

ResolvedVersion resolve_version(const Json& version, const Context& context) {
  if (!version.is_object()) {
    throw CoreError("invalid_version", "version JSON must be an object");
  }
  if (version.contains("inheritsFrom") && !version["inheritsFrom"].is_null()) {
    throw CoreError(
        "unsupported_version",
        "inherited versions (inheritsFrom) are not supported yet; this "
        "milestone launches vanilla Minecraft versions only");
  }

  ResolvedVersion resolved;
  resolved.id = required_string(version, "id", "version JSON");
  require_safe_segment(resolved.id, "version id");
  resolved.type = optional_string(version, "type", "release");
  resolved.mainClass = required_string(version, "mainClass", "version JSON");
  if (resolved.mainClass.empty()) {
    throw CoreError("invalid_version", "version mainClass must not be empty");
  }

  if (const auto javaIt = version.find("javaVersion");
      javaIt != version.end() && javaIt->is_object()) {
    resolved.javaMajor = integer_field(*javaIt, "majorVersion", 8);
  }
  if (resolved.javaMajor <= 0) {
    throw CoreError("invalid_version",
                    "version javaVersion.majorVersion must be positive");
  }

  const auto downloadsIt = version.find("downloads");
  if (downloadsIt == version.end() || !downloadsIt->is_object()) {
    throw CoreError("invalid_version",
                    "version JSON is missing the downloads object");
  }
  const auto clientIt = downloadsIt->find("client");
  if (clientIt == downloadsIt->end() || !clientIt->is_object()) {
    throw CoreError("invalid_version",
                    "version JSON has no client download; server-only "
                    "versions cannot be installed");
  }
  resolved.client = parse_download(
      *clientIt, "versions/" + resolved.id + "/" + resolved.id + ".jar",
      "version");

  const auto assetIndexIt = version.find("assetIndex");
  if (assetIndexIt == version.end() || !assetIndexIt->is_object()) {
    throw CoreError("invalid_version", "version JSON has no assetIndex");
  }
  resolved.assetIndexId = required_string(*assetIndexIt, "id", "assetIndex");
  require_safe_segment(resolved.assetIndexId, "assetIndex id");
  resolved.assetIndex = parse_download(
      *assetIndexIt, "assets/indexes/" + resolved.assetIndexId + ".json",
      "assetIndex");

  const auto librariesIt = version.find("libraries");
  if (librariesIt != version.end() && !librariesIt->is_null()) {
    if (!librariesIt->is_array()) {
      throw CoreError("invalid_version", "version libraries must be an array");
    }
    for (const auto& library : *librariesIt) {
      if (!library.is_object()) {
        throw CoreError("invalid_version", "a library entry must be an object");
      }
      if (!library_allowed(library, context)) {
        continue;
      }

      const auto downloadsLibraryIt = library.find("downloads");
      if (downloadsLibraryIt == library.end() ||
          !downloadsLibraryIt->is_object()) {
        if (library.contains("name")) {
          throw CoreError(
              "unsupported_version",
              "this version uses the legacy name-only library format, which "
              "is not supported yet");
        }
        continue;
      }
      const Json& libraryDownloads = *downloadsLibraryIt;

      const auto artifactIt = libraryDownloads.find("artifact");
      if (artifactIt != libraryDownloads.end() && artifactIt->is_object()) {
        std::string rawPath =
            required_string(*artifactIt, "path", "library artifact");
        require_safe_relative_path(rawPath, "library artifact path");
        Download download = parse_download(
            *artifactIt, "libraries/" + rawPath, "library", rawPath);
        resolved.libraries.push_back(LibraryEntry{download, true, std::nullopt});
      }

      const auto nativesIt = library.find("natives");
      if (nativesIt != library.end() && nativesIt->is_object()) {
        const auto classifierIt = nativesIt->find(context.os.name);
        if (classifierIt != nativesIt->end() && classifierIt->is_string()) {
          std::string classifier = classifierIt->get<std::string>();
          const std::string bitness =
              context.os.arch == "x86" || context.os.arch == "arm" ? "32"
                                                                    : "64";
          replace_all(classifier, "${arch}", bitness);

          const auto classifiersIt = libraryDownloads.find("classifiers");
          if (classifiersIt != libraryDownloads.end() &&
              classifiersIt->is_object()) {
            const auto nativeIt = classifiersIt->find(classifier);
            if (nativeIt != classifiersIt->end() && nativeIt->is_object()) {
              std::string rawPath =
                  required_string(*nativeIt, "path", "native classifier");
              require_safe_relative_path(rawPath,
                                         "native classifier artifact path");
              Download nativeDownload =
                  parse_download(*nativeIt, "libraries/" + rawPath,
                                 "libraryNative", rawPath);
              NativeExtract extraction{
                  "libraries/" + rawPath, extraction_excludes(library)};
              resolved.libraries.push_back(
                  LibraryEntry{nativeDownload, false, extraction});
            }
          }
        }
      }
    }
  }

  const auto loggingIt = version.find("logging");
  if (loggingIt != version.end() && loggingIt->is_object()) {
    const auto loggingClientIt = loggingIt->find("client");
    if (loggingClientIt != loggingIt->end() &&
        loggingClientIt->is_object()) {
      const auto fileIt = loggingClientIt->find("file");
      if (fileIt != loggingClientIt->end() && fileIt->is_object()) {
        std::string fileId = required_string(*fileIt, "id", "logging file");
        require_safe_segment(fileId, "logging file id");
        resolved.logging =
            parse_download(*fileIt, "assets/log_configs/" + fileId,
                           "loggingConfig");
        resolved.loggingArgument =
            optional_string(*loggingClientIt, "argument");
      }
    }
  }

  return resolved;
}

bool path_is_absolute(const std::string& path, const std::string& osName) {
  if (path.empty() || path.find('\0') != std::string::npos) {
    return false;
  }
  if (osName == "windows") {
    if (path.size() >= 3 &&
        std::isalpha(static_cast<unsigned char>(path[0])) != 0 &&
        path[1] == ':' && (path[2] == '\\' || path[2] == '/')) {
      return true;
    }
    return path.size() >= 2 &&
           ((path[0] == '\\' && path[1] == '\\') ||
            (path[0] == '/' && path[1] == '/'));
  }
  return path.front() == '/';
}

std::string require_absolute(const Json& request, const char* key,
                             const std::string& osName) {
  const std::string value = required_string(request, key, "launch request");
  if (!path_is_absolute(value, osName)) {
    throw CoreError("invalid_request",
                    std::string("field '") + key +
                        "' must be an absolute path");
  }
  return value;
}

std::string join_path(const std::string& base, const std::string& relative,
                      const std::string& osName) {
  const char separator = osName == "windows" ? '\\' : '/';
  std::string result = base;
  while (result.size() > 1 && (result.back() == '/' || result.back() == '\\')) {
    result.pop_back();
  }
  result.push_back(separator);
  for (const char character : relative) {
    result.push_back(character == '/' ? separator : character);
  }
  return result;
}

std::string classpath_entry(const std::string& base,
                            const std::string& relative) {
  std::string normalizedBase = base;
  std::replace(normalizedBase.begin(), normalizedBase.end(), '\\', '/');
  while (normalizedBase.size() > 1 && normalizedBase.back() == '/') {
    normalizedBase.pop_back();
  }
  return normalizedBase + "/" + relative;
}

std::string substitute_placeholders(
    const std::string& text,
    const std::map<std::string, std::string>& variables) {
  std::string result;
  result.reserve(text.size());
  std::size_t cursor = 0;
  while (cursor < text.size()) {
    const std::size_t opening = text.find("${", cursor);
    if (opening == std::string::npos) {
      result.append(text, cursor, std::string::npos);
      break;
    }
    result.append(text, cursor, opening - cursor);
    const std::size_t closing = text.find('}', opening + 2);
    if (closing == std::string::npos) {
      result.append(text, opening, std::string::npos);
      break;
    }
    const std::string key = text.substr(opening + 2, closing - opening - 2);
    const auto it = variables.find(key);
    if (it != variables.end()) {
      result.append(it->second);
    }
    cursor = closing + 1;
  }
  return result;
}

std::vector<std::string> evaluate_argument_entries(
    const Json& entries, const Context& context,
    const std::map<std::string, std::string>& variables) {
  if (!entries.is_array()) {
    throw CoreError("invalid_version", "arguments must be an array");
  }
  std::vector<std::string> result;
  for (const auto& entry : entries) {
    if (entry.is_string()) {
      result.push_back(
          substitute_placeholders(entry.get<std::string>(), variables));
      continue;
    }
    if (!entry.is_object()) {
      throw CoreError("invalid_version",
                      "an argument entry must be a string or an object");
    }
    const auto rulesIt = entry.find("rules");
    if (rulesIt != entry.end() &&
        !rules_allow(&*rulesIt, context)) {
      continue;
    }
    const auto valueIt = entry.find("value");
    if (valueIt == entry.end()) {
      continue;
    }
    if (valueIt->is_string()) {
      result.push_back(substitute_placeholders(
          valueIt->get<std::string>(), variables));
    } else if (valueIt->is_array()) {
      for (const auto& value : *valueIt) {
        if (!value.is_string()) {
          throw CoreError("invalid_version",
                          "argument value arrays may only contain strings");
        }
        result.push_back(
            substitute_placeholders(value.get<std::string>(), variables));
      }
    } else {
      throw CoreError("invalid_version",
                      "argument value must be a string or an array");
    }
  }
  return result;
}

std::vector<std::string> tokenize_legacy_arguments(
    const std::string& arguments) {
  std::vector<std::string> tokens;
  std::string current;
  bool inToken = false;
  char quote = '\0';
  for (std::size_t index = 0; index < arguments.size(); ++index) {
    const char character = arguments[index];
    if (quote != '\0') {
      if (character == '\\' && index + 1 < arguments.size()) {
        current.push_back(arguments[++index]);
      } else if (character == quote) {
        quote = '\0';
      } else {
        current.push_back(character);
      }
      continue;
    }
    if (character == '"' || character == '\'') {
      quote = character;
      inToken = true;
    } else if (std::isspace(static_cast<unsigned char>(character)) != 0) {
      if (inToken) {
        tokens.push_back(current);
        current.clear();
        inToken = false;
      }
    } else if (character == '\\' && index + 1 < arguments.size()) {
      current.push_back(arguments[++index]);
      inToken = true;
    } else {
      current.push_back(character);
      inToken = true;
    }
  }
  if (inToken) {
    tokens.push_back(current);
  }
  return tokens;
}

std::string compact_uuid(const std::string& value) {
  std::string result;
  for (const char character : value) {
    if (character != '-') {
      result.push_back(
          static_cast<char>(std::tolower(static_cast<unsigned char>(character))));
    }
  }
  const bool valid =
      result.size() == 32 &&
      std::all_of(result.begin(), result.end(), [](const unsigned char c) {
        return std::isxdigit(c) != 0;
      });
  if (!valid) {
    throw CoreError("invalid_account",
                    "account.uuid must be a 32-character hexadecimal UUID");
  }
  return result;
}

std::string user_properties_value(const Json& account) {
  const auto it = account.find("userProperties");
  if (it == account.end() || it->is_null()) {
    return "{}";
  }
  if (it->is_string()) {
    return it->get<std::string>();
  }
  if (it->is_object()) {
    return it->dump();
  }
  throw CoreError("invalid_account",
                  "account.userProperties must be a JSON string or object");
}

std::vector<std::string> default_jvm_arguments(
    const std::map<std::string, std::string>& variables) {
  const std::vector<std::string> raw = {
      "-Djava.library.path=${natives_directory}",
      "-Dminecraft.launcher.brand=${launcher_name}",
      "-Dminecraft.launcher.version=${launcher_version}",
      "-cp",
      "${classpath}",
  };
  std::vector<std::string> result;
  for (const auto& argument : raw) {
    result.push_back(substitute_placeholders(argument, variables));
  }
  return result;
}

}  // namespace

Json plan_install(const std::string& version_json, const Json& request) {
  const Json version = parse_json_object(version_json, "version JSON");
  const Context context = parse_context(request);
  const ResolvedVersion resolved = resolve_version(version, context);

  Json artifacts = Json::array();
  artifacts.push_back(Json{
      {"kind", "versionJson"},
      {"path", "versions/" + resolved.id + "/" + resolved.id + ".json"}});
  artifacts.push_back(download_json(resolved.client));
  artifacts.push_back(download_json(resolved.assetIndex));
  for (const LibraryEntry& library : resolved.libraries) {
    artifacts.push_back(download_json(library.download));
  }
  if (resolved.logging.has_value()) {
    artifacts.push_back(download_json(*resolved.logging));
  }

  Json natives = Json::array();
  for (const LibraryEntry& library : resolved.libraries) {
    if (library.native.has_value()) {
      natives.push_back(Json{
          {"jar", library.native->jarPath},
          {"excludes", library.native->excludes}});
    }
  }

  Json result{
      {"ok", true},
      {"id", resolved.id},
      {"type", resolved.type},
      {"mainClass", resolved.mainClass},
      {"javaMajor", resolved.javaMajor},
      {"artifacts", std::move(artifacts)},
      {"natives", std::move(natives)},
      {"assetIndex",
       Json{{"id", resolved.assetIndexId},
            {"path", resolved.assetIndex.path}}},
      {"resourcesBaseUrl", kResourcesBase},
  };
  if (!resolved.loggingArgument.empty()) {
    result["loggingArgument"] = resolved.loggingArgument;
  }
  return result;
}

Json build_launch(const std::string& version_json, const Json& request) {
  const Json version = parse_json_object(version_json, "version JSON");
  Context context = parse_context(request);

  int windowWidth = 0;
  int windowHeight = 0;
  bool fullscreen = false;
  const auto windowIt = request.find("window");
  if (windowIt != request.end() && !windowIt->is_null()) {
    if (!windowIt->is_object()) {
      throw CoreError("invalid_request", "field 'window' must be an object");
    }
    windowWidth = integer_field(*windowIt, "width", 0);
    windowHeight = integer_field(*windowIt, "height", 0);
    if ((windowWidth > 0) != (windowHeight > 0)) {
      throw CoreError("invalid_request",
                      "window.width and window.height must be supplied "
                      "together");
    }
    if (windowWidth < 0 || windowHeight < 0 || windowWidth > 16384 ||
        windowHeight > 16384) {
      throw CoreError("invalid_request",
                      "window dimensions must be between 1 and 16384");
    }
    const auto fullscreenIt = windowIt->find("fullscreen");
    if (fullscreenIt != windowIt->end() && !fullscreenIt->is_null()) {
      if (!fullscreenIt->is_boolean()) {
        throw CoreError("invalid_request",
                        "field 'window.fullscreen' must be a boolean");
      }
      fullscreen = fullscreenIt->get<bool>();
    }
    if (windowWidth > 0) {
      context.features["has_custom_resolution"] = true;
    }
  }

  const ResolvedVersion resolved = resolve_version(version, context);

  const std::string gameDir =
      require_absolute(request, "gameDir", context.os.name);
  const std::string assetsDir =
      require_absolute(request, "assetsDir", context.os.name);
  const std::string librariesDir =
      require_absolute(request, "librariesDir", context.os.name);
  const std::string nativesDir =
      require_absolute(request, "nativesDir", context.os.name);
  const std::string clientJar =
      require_absolute(request, "clientJar", context.os.name);
  std::string loggingConfigPath;
  if (const auto loggingPathIt = request.find("loggingConfigPath");
      loggingPathIt != request.end() && !loggingPathIt->is_null()) {
    if (!loggingPathIt->is_string()) {
      throw CoreError("invalid_request",
                      "field 'loggingConfigPath' must be a string");
    }
    loggingConfigPath = loggingPathIt->get<std::string>();
    if (!path_is_absolute(loggingConfigPath, context.os.name)) {
      throw CoreError("invalid_request",
                      "field 'loggingConfigPath' must be an absolute path");
    }
  }

  const auto accountIt = request.find("account");
  if (accountIt == request.end() || !accountIt->is_object()) {
    throw CoreError("invalid_account",
                    "launch request must contain an account object");
  }
  const Json& account = *accountIt;
  const std::string accountName =
      required_string(account, "name", "account");
  if (trim_ascii(accountName).empty()) {
    throw CoreError("invalid_account", "account.name must not be empty");
  }
  const std::string accountUuid =
      compact_uuid(required_string(account, "uuid", "account"));
  const std::string accessToken =
      optional_string(account, "accessToken", "0");
  const std::string userType =
      optional_string(account, "userType", "legacy");
  const std::string clientId = optional_string(account, "clientId");
  const std::string xuid = optional_string(account, "xuid");
  const std::string userProperties = user_properties_value(account);

  const int memoryMb = integer_field(request, "memoryMb", 2048);
  if (memoryMb < 256 || memoryMb > 65536) {
    throw CoreError("invalid_request",
                    "memoryMb must be between 256 and 65536");
  }

  const std::string launcherName =
      optional_string(request, "launcherName", "Dopllon");
  const std::string launcherVersion =
      optional_string(request, "launcherVersion", DOPLLON_CORE_VERSION);
  const std::vector<std::string> extraJvmArgs =
      optional_string_array(request, "extraJvmArgs");
  const std::vector<std::string> extraGameArgs =
      optional_string_array(request, "extraGameArgs");

  const std::string classpathSeparator =
      context.os.name == "windows" ? ";" : ":";
  std::vector<std::string> classpathEntries;
  for (const LibraryEntry& library : resolved.libraries) {
    if (!library.classpath) {
      continue;
    }
    classpathEntries.push_back(classpath_entry(
        librariesDir, strip_libraries_prefix(library.download.path)));
  }

  // The client jar is already an absolute file name; normalise separators
  // without appending a trailing slash.
  std::string clientClasspath = clientJar;
  std::replace(clientClasspath.begin(), clientClasspath.end(), '\\', '/');
  classpathEntries.push_back(clientClasspath);
  std::string classpath;
  for (std::size_t index = 0; index < classpathEntries.size(); ++index) {
    if (index != 0) {
      classpath += classpathSeparator;
    }
    classpath += classpathEntries[index];
  }

  std::map<std::string, std::string> variables;
  variables["classpath"] = classpath;
  variables["classpath_separator"] = classpathSeparator;
  variables["library_directory"] = librariesDir;
  variables["natives_directory"] = nativesDir;
  variables["game_directory"] = gameDir;
  variables["assets_root"] = assetsDir;
  variables["game_assets"] = assetsDir;
  variables["assets_index_name"] = resolved.assetIndexId;
  variables["auth_player_name"] = accountName;
  variables["version_name"] = resolved.id;
  variables["version_type"] = resolved.type;
  variables["auth_uuid"] = accountUuid;
  variables["auth_access_token"] = accessToken;
  variables["auth_session"] =
      "token:" + accessToken + ":" + accountUuid;
  variables["clientid"] = clientId;
  variables["auth_xuid"] = xuid;
  variables["user_type"] = userType;
  variables["user_properties"] = userProperties;
  variables["launcher_name"] = launcherName;
  variables["launcher_version"] = launcherVersion;
  variables["resolution_width"] =
      windowWidth > 0 ? std::to_string(windowWidth) : "";
  variables["resolution_height"] =
      windowHeight > 0 ? std::to_string(windowHeight) : "";
  // Quick-play placeholders are intentionally empty until quick play lands.
  variables["quickPlayPath"] = "";
  variables["quickPlaySingleplayer"] = "";
  variables["quickPlayMultiplayer"] = "";
  variables["quickPlayRealms"] = "";

  std::vector<std::string> jvmArguments;
  const Json* argumentsObject = nullptr;
  if (const auto argumentsIt = version.find("arguments");
      argumentsIt != version.end() && argumentsIt->is_object()) {
    argumentsObject = &*argumentsIt;
  }

  if (argumentsObject != nullptr) {
    const auto jvmIt = argumentsObject->find("jvm");
    if (jvmIt != argumentsObject->end() && jvmIt->is_array() &&
        !jvmIt->empty()) {
      jvmArguments =
          evaluate_argument_entries(*jvmIt, context, variables);
    }
  }
  if (jvmArguments.empty()) {
    jvmArguments = default_jvm_arguments(variables);
  }
  if (!resolved.loggingArgument.empty() && !loggingConfigPath.empty()) {
    auto loggingVariables = variables;
    loggingVariables["path"] = loggingConfigPath;
    jvmArguments.push_back(substitute_placeholders(
        resolved.loggingArgument, loggingVariables));
  }

  std::vector<std::string> gameArguments;
  if (argumentsObject != nullptr) {
    const auto gameIt = argumentsObject->find("game");
    if (gameIt != argumentsObject->end()) {
      gameArguments =
          evaluate_argument_entries(*gameIt, context, variables);
    }
  }
  if (gameArguments.empty()) {
    const auto legacyIt = version.find("minecraftArguments");
    if (legacyIt != version.end() && legacyIt->is_string()) {
      for (const std::string& token :
           tokenize_legacy_arguments(legacyIt->get<std::string>())) {
        gameArguments.push_back(
            substitute_placeholders(token, variables));
      }
    }
  }
  if (fullscreen) {
    gameArguments.push_back("--fullscreen");
  }

  for (const std::string& extra : extraJvmArgs) {
    jvmArguments.push_back(
        substitute_placeholders(extra, variables));
  }
  for (const std::string& extra : extraGameArgs) {
    gameArguments.push_back(
        substitute_placeholders(extra, variables));
  }

  std::vector<std::string> fullArguments;
  // Fixed initial and maximum heap. Later user-supplied arguments can
  // override these, as in the vanilla launcher.
  fullArguments.push_back(
      "-Xms" + std::to_string(std::min(memoryMb, 256)) + "M");
  fullArguments.push_back("-Xmx" + std::to_string(memoryMb) + "M");
  fullArguments.insert(fullArguments.end(), jvmArguments.begin(),
                       jvmArguments.end());
  fullArguments.push_back(resolved.mainClass);
  fullArguments.insert(fullArguments.end(), gameArguments.begin(),
                       gameArguments.end());

  for (const std::string& argument : fullArguments) {
    if (argument.find('\0') != std::string::npos) {
      throw CoreError("invalid_request",
                      "an argument contains an embedded NUL character");
    }
  }

  Json nativeJars = Json::array();
  for (const LibraryEntry& library : resolved.libraries) {
    if (library.native.has_value()) {
      nativeJars.push_back(classpath_entry(
          librariesDir, strip_libraries_prefix(library.download.path)));
    }
  }

  return Json{
      {"ok", true},
      {"javaMajor", resolved.javaMajor},
      {"mainClass", resolved.mainClass},
      {"classpath", classpathEntries},
      {"nativesJars", std::move(nativeJars)},
      {"jvmArgs", jvmArguments},
      {"gameArgs", gameArguments},
      {"arguments", fullArguments},
  };
}

}  // namespace dopllon::minecraft
