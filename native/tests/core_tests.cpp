// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

#include "dopllon/core.h"

#include <nlohmann/json.hpp>

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>

#if defined(_WIN32)
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#endif

using Json = nlohmann::json;

namespace {

int g_failures = 0;
int g_checks = 0;

void check(bool condition, const std::string& message) {
  ++g_checks;
  if (!condition) {
    ++g_failures;
    std::cerr << "  FAIL: " << message << '\n';
  }
}

struct OwnedText {
  char* value;
  ~OwnedText() {
    if (value != nullptr) {
      dopllon_free(value);
    }
  }
};

Json take(char* text) {
  if (text == nullptr) {
    throw std::runtime_error("native core returned a null pointer");
  }
  OwnedText owner{text};
  return Json::parse(text);
}

Json plan(const Json& version, const Json& request) {
  const std::string versionText = version.dump();
  const std::string requestText = request.dump();
  return take(dopllon_plan_minecraft(versionText.c_str(), requestText.c_str()));
}

Json launch(const Json& version, const Json& request) {
  const std::string versionText = version.dump();
  const std::string requestText = request.dump();
  Json result = take(
      dopllon_build_minecraft_launch(versionText.c_str(), requestText.c_str()));
  if (result.value("ok", false) != true) {
    std::cerr << "  launch returned: " << result.dump() << '\n';
  }
  return result;
}

Json startProcess(const std::string& executable,
                  const std::vector<std::string>& arguments,
                  const std::string& workingDirectory,
                  const std::string& logPath) {
  const Json request = {{"executable", executable},
                        {"arguments", arguments},
                        {"workingDirectory", workingDirectory},
                        {"logPath", logPath}};
  const std::string requestText = request.dump();
  return take(dopllon_start_process(requestText.c_str()));
}

Json publish(const std::string& source, const std::string& destination) {
  const Json request = {{"source", source}, {"destination", destination}};
  const std::string requestText = request.dump();
  return take(dopllon_publish_new_file(requestText.c_str()));
}

Json fetchPlan(const Json& version, const std::string& osName = "windows",
               const Json& features = Json::object()) {
  const Json request = {{"os",
                         {{"name", osName},
                          {"version", "10.0"},
                          {"arch", "x64"}}},
                        {"features", features}};
  Json result = plan(version, request);
  if (result.value("ok", false) != true) {
    std::cerr << "  plan returned: " << result.dump() << '\n';
  }
  return result;
}

std::string readFile(const std::filesystem::path& path) {
  std::ifstream stream(path, std::ios::binary);
  if (!stream) {
    throw std::runtime_error("could not read " + path.string());
  }
  std::ostringstream buffer;
  buffer << stream.rdbuf();
  return buffer.str();
}

void writeFile(const std::filesystem::path& path, const std::string& content) {
  std::filesystem::create_directories(path.parent_path());
  std::ofstream stream(path, std::ios::binary | std::ios::trunc);
  if (!stream) {
    throw std::runtime_error("could not write " + path.string());
  }
  stream.write(content.data(), static_cast<std::streamsize>(content.size()));
  stream.close();
  if (!stream) {
    throw std::runtime_error("could not finish writing " + path.string());
  }
}

std::filesystem::path testTempRoot() {
  const auto stamp =
      std::chrono::steady_clock::now().time_since_epoch().count();
  const std::filesystem::path root =
      std::filesystem::u8path(DOPLLON_TEST_BINARY_DIR) / "test-tmp" /
      ("dopllon_" + std::to_string(stamp));
  std::filesystem::create_directories(root);
  return root;
}

bool contains(const Json& array, const std::string& value) {
  return std::any_of(array.begin(), array.end(), [&](const Json& entry) {
    return entry.is_string() && entry.get<std::string>() == value;
  });
}

std::string valueAfter(const Json& arguments, const std::string& flag) {
  for (std::size_t index = 0; index + 1 < arguments.size(); ++index) {
    if (arguments[index].is_string() &&
        arguments[index].get<std::string>() == flag) {
      return arguments[index + 1].get<std::string>();
    }
  }
  return {};
}

Json download(const std::string& path, const char sha1Fill, int size = 1) {
  return Json{{"path", path},
              {"url", "https://example.invalid/" + path},
              {"sha1", std::string(40, sha1Fill)},
              {"size", size}};
}

Json syntheticVersion() {
  Json allowed = {{"name", "allowed:artifact:1"},
                  {"downloads", {{"artifact", download("allowed/artifact-1.jar", 'c', 10)}}}};
  Json linuxOnly = {
      {"name", "linux-only:artifact:1"},
      {"rules", Json::array({Json{{"action", "allow"}, {"os", {{"name", "linux"}}}}})},
      {"downloads", {{"artifact", download("linux-only/artifact-1.jar", 'd', 11)}}}};
  Json exceptOsx = {
      {"name", "except-osx:artifact:1"},
      {"rules",
       Json::array({Json{{"action", "allow"}},
                    Json{{"action", "disallow"}, {"os", {{"name", "osx"}}}}})},
      {"downloads", {{"artifact", download("except-osx/artifact-1.jar", 'e', 12)}}}};
  Json modernNative = {
      {"name", "modern-native:artifact:1:natives-windows"},
      {"rules", Json::array({Json{{"action", "allow"}, {"os", {{"name", "windows"}}}}})},
      {"downloads", {{"artifact", download("modern-native/artifact-1-natives-windows.jar", 'f', 13)}}}};

  Json classifiers = {
      {"natives-windows-64",
       download("legacy-natives/artifact-1-natives-windows-64.jar", '1', 14)}};
  Json legacyNatives = {
      {"name", "legacy-natives:artifact:1"},
      {"downloads",
       {{"artifact", download("legacy-natives/artifact-1.jar", '2', 15)},
        {"classifiers", classifiers}}},
      {"natives", {{"windows", "natives-windows-${arch}"}}},
      {"extract", {{"exclude", Json::array({"META-INF/", "example/"})}}}};

  Json customResolution = {
      {"name", "custom-resolution:artifact:1"},
      {"rules",
       Json::array({Json{{"action", "allow"},
                         {"features", {{"has_custom_resolution", true}}}}})},
      {"downloads", {{"artifact", download("custom-resolution/artifact-1.jar", '3', 16)}}}};

  Json osxOnlyJvm = {
      {"rules", Json::array({Json{{"action", "allow"}, {"os", {{"name", "osx"}}}}})},
      {"value", "-XstartOnFirstThread"}};
  Json widthAndHeight = {
      {"rules", Json::array({Json{{"action", "allow"},
                                   {"features", {{"has_custom_resolution", true}}}}})},
      {"value", Json::array({"--width", "${resolution_width}", "--height",
                             "${resolution_height}"})}};
  Json loggingFile = download("test-log.xml", '4', 5);
  loggingFile["id"] = "test-log.xml";
  Json logger = {
      {"argument", "-Dlog4j.configurationFile=${path}"},
      {"file", loggingFile}};

  return Json{
      {"id", "test-version"},
      {"type", "release"},
      {"mainClass", "example.Main"},
      {"javaVersion", {{"majorVersion", 17}}},
      {"downloads",
       {{"client", download("client.jar", 'a', 3)}}},
      {"assetIndex",
       {{"id", "test-assets"},
        {"url", "https://example.invalid/index.json"},
        {"sha1", std::string(40, 'b')},
        {"size", 4}}},
      {"libraries",
       Json::array({allowed, linuxOnly, exceptOsx, modernNative, legacyNatives,
                    customResolution})},
      {"arguments",
       {{"jvm",
         Json::array({"-Djava.library.path=${natives_directory}", "-cp",
                      "${classpath}", osxOnlyJvm})},
        {"game",
         Json::array({"--username", "${auth_player_name}", "--version",
                      "${version_name}", "--uuid", "${auth_uuid}",
                      "--accessToken", "${auth_access_token}", "--userType",
                      "${user_type}", "--versionType", "${version_type}",
                      widthAndHeight})}}},
      {"logging", {{"client", logger}}},
  };
}

Json launchRequest() {
  return Json{
      {"gameDir", "C:/DopllonTest/game"},
      {"assetsDir", "C:/DopllonTest/assets"},
      {"librariesDir", "C:/DopllonTest/libraries"},
      {"nativesDir", "C:/DopllonTest/natives"},
      {"clientJar", "C:/DopllonTest/versions/test-version/test-version.jar"},
      {"loggingConfigPath", "C:/DopllonTest/assets/log_configs/test-log.xml"},
      {"account",
       {{"name", "Steve"},
        {"uuid", "5627dd98-e6be-3c21-b8a8-e92344183641"},
        {"accessToken", "0"},
        {"userType", "legacy"}}},
      {"memoryMb", 1024},
      {"window", {{"width", 1280}, {"height", 720}}},
      {"os", {{"name", "windows"}, {"version", "10.0"}, {"arch", "x64"}}},
  };
}

void testOfflineAccount() {
  Json notch = take(dopllon_offline_account("Notch"));
  check(notch["ok"] == true, "Notch offline account succeeds");
  check(notch["uuid"] == "b50ad385-829d-3141-a216-7e7d7539ba7f",
        "offline UUID matches the published v3 vector");
  check(notch["compactUuid"] == "b50ad385829d3141a2167e7d7539ba7f",
        "compact offline UUID is the versioned UUID without dashes");

  Json steve = take(dopllon_offline_account(" Steve "));
  check(steve["uuid"] == "5627dd98-e6be-3c21-b8a8-e92344183641",
        "offline names are trimmed before hashing");

  Json shortName = take(dopllon_offline_account("ab"));
  check(shortName["ok"] == false &&
            shortName["error"]["code"] == "invalid_username",
        "too-short offline names are rejected");

  Json invalidCharacters = take(dopllon_offline_account("bad name"));
  check(invalidCharacters["ok"] == false,
        "offline names with spaces are rejected");
}

void testLatestFixturePlan() {
  const std::filesystem::path fixturePath =
      std::filesystem::u8path(DOPLLON_TEST_FIXTURE_DIR) / "version.json";
  const Json version = Json::parse(readFile(fixturePath));
  const Json result = fetchPlan(version);
  check(result["ok"] == true, "current Mojang version fixture plans cleanly");
  check(result["id"] == version["id"], "plan keeps the version id");
  check(result["javaMajor"] == 25, "current Java major is read from metadata");
  check(result["mainClass"] == "net.minecraft.client.main.Main",
        "main class is exposed to the UI");
  check(result["resourcesBaseUrl"] ==
            "https://resources.download.minecraft.net",
        "asset resource base is provided");
  check(result["artifacts"].size() >= 70,
        "plan includes the client, checksum metadata, libraries, and logging");

  std::set<std::string> paths;
  bool hasVersionJson = false;
  bool hasClient = false;
  bool hasAssetIndex = false;
  bool hasLibrary = false;
  bool hasLogging = false;
  for (const Json& artifact : result["artifacts"]) {
    const std::string path = artifact["path"].get<std::string>();
    check(!path.empty() && path.find("..") == std::string::npos &&
              path.front() != '/' && path.find('\\') == std::string::npos,
          "artifact path stays inside the instance: " + path);
    check(paths.insert(path).second, "artifact paths are unique: " + path);
    hasVersionJson |= artifact["kind"] == "versionJson";
    hasClient |= artifact["kind"] == "version";
    hasAssetIndex |= artifact["kind"] == "assetIndex";
    hasLibrary |= artifact["kind"] == "library";
    hasLogging |= artifact["kind"] == "loggingConfig";
    if (artifact["kind"] != "versionJson") {
      check(artifact["url"].is_string(), "download has a URL: " + path);
      check(artifact["sha1"].is_string() &&
                artifact["sha1"].get<std::string>().size() == 40,
            "download has a SHA-1: " + path);
      check(artifact["size"].is_number_unsigned(),
            "download size is carried as an unsigned number: " + path);
    }
  }
  check(hasVersionJson && hasClient && hasAssetIndex && hasLibrary && hasLogging,
        "plan covers every artifact class");
  check(result["assetIndex"]["id"] == version["assetIndex"]["id"],
        "asset index id matches the version metadata");
}

void testRulesAndPlan() {
  const Json version = syntheticVersion();
  const Json windowsPlan = fetchPlan(version);
  check(windowsPlan["ok"] == true, "synthetic version plans");
  std::set<std::string> artifacts;
  for (const Json& artifact : windowsPlan["artifacts"]) {
    artifacts.insert(artifact["path"].get<std::string>());
  }
  check(artifacts.count("libraries/allowed/artifact-1.jar") == 1,
        "always-allowed library is planned");
  check(artifacts.count("libraries/except-osx/artifact-1.jar") == 1,
        "allow-all plus disallow-osx library is planned on Windows");
  check(artifacts.count("libraries/modern-native/artifact-1-natives-windows.jar") == 1,
        "Windows native jar is planned on Windows");
  check(artifacts.count("libraries/legacy-natives/artifact-1-natives-windows-64.jar") == 1,
        "legacy native classifier is planned");
  check(artifacts.count("libraries/linux-only/artifact-1.jar") == 0,
        "Linux-only library is excluded on Windows");
  check(artifacts.count("libraries/custom-resolution/artifact-1.jar") == 0,
        "feature-gated library is excluded without the feature");
  check(windowsPlan["natives"].size() == 1,
        "legacy native jar is marked for extraction");
  check(windowsPlan["natives"][0]["jar"] ==
            "libraries/legacy-natives/artifact-1-natives-windows-64.jar",
        "native extraction points at the selected classifier jar");
  check(contains(windowsPlan["natives"][0]["excludes"], "example/"),
        "extraction carries the manifest's exclude rules");

  const Json withResolution =
      fetchPlan(version, "windows", Json{{"has_custom_resolution", true}});
  bool resolutionLibrary = false;
  for (const Json& artifact : withResolution["artifacts"]) {
    resolutionLibrary |=
        artifact["path"] == "libraries/custom-resolution/artifact-1.jar";
  }
  check(resolutionLibrary, "feature-enabled library is planned when enabled");

  const Json linuxPlan = fetchPlan(version, "linux");
  std::set<std::string> linuxArtifacts;
  for (const Json& artifact : linuxPlan["artifacts"]) {
    linuxArtifacts.insert(artifact["path"].get<std::string>());
  }
  check(linuxArtifacts.count("libraries/linux-only/artifact-1.jar") == 1,
        "Linux-only library is included on Linux");
  check(linuxArtifacts.count(
            "libraries/modern-native/artifact-1-natives-windows.jar") == 0,
        "Windows-only library is excluded on Linux");
  check(linuxPlan["natives"].empty(),
        "no Windows legacy native extraction happens on Linux");
}

void testLaunchConstruction() {
  const Json version = syntheticVersion();
  const Json result = launch(version, launchRequest());
  check(result["ok"] == true, "launch arguments build for the synthetic version");
  check(result["javaMajor"] == 17, "launch reports the required Java major");
  check(result["mainClass"] == "example.Main", "launch reports the main class");

  const Json& classpath = result["classpath"];
  check(contains(classpath, "C:/DopllonTest/libraries/allowed/artifact-1.jar"),
        "normal library is on the classpath");
  check(contains(classpath, "C:/DopllonTest/libraries/except-osx/artifact-1.jar"),
        "multi-rule library survives the last matching allow");
  check(contains(classpath, "C:/DopllonTest/libraries/custom-resolution/artifact-1.jar"),
        "resolution-gated library is enabled by a window size");
  check(!contains(classpath, "C:/DopllonTest/libraries/linux-only/artifact-1.jar"),
        "Linux-only library stays off a Windows classpath");
  check(!contains(classpath,
                  "C:/DopllonTest/libraries/legacy-natives/artifact-1-natives-windows-64.jar"),
        "legacy native classifier is extracted, not put on the classpath");
  check(classpath.back() ==
            "C:/DopllonTest/versions/test-version/test-version.jar",
        "client jar is the last classpath entry");

  std::string classpathString;
  for (std::size_t index = 0; index < classpath.size(); ++index) {
    if (index != 0) {
      classpathString.push_back(';');
    }
    classpathString += classpath[index].get<std::string>();
  }
  check(contains(result["jvmArgs"], classpathString),
        "JVM arguments contain the joined Windows classpath");
  check(contains(result["jvmArgs"], "-Dlog4j.configurationFile=C:/DopllonTest/assets/log_configs/test-log.xml"),
        "logging configuration argument is injected");
  check(!contains(result["jvmArgs"], "-XstartOnFirstThread"),
        "macOS-only JVM argument is filtered");

  const Json& args = result["arguments"];
  check(contains(args, "example.Main"), "main class is in the final argv");
  check(contains(args, "-Xmx1024M"), "requested memory is applied");
  check(contains(args, "-Xms256M"), "initial heap is bounded");
  check(valueAfter(args, "--username") == "Steve",
        "player name is substituted");
  check(valueAfter(args, "--uuid") == "5627dd98e6be3c21b8a8e92344183641",
        "account UUID is passed without dashes");
  check(valueAfter(args, "--accessToken") == "0",
        "offline access token is substituted");
  check(valueAfter(args, "--versionType") == "release",
        "version type is substituted");
  check(valueAfter(args, "--userType") == "legacy",
        "account user type is substituted");
  check(valueAfter(args, "--width") == "1280" &&
            valueAfter(args, "--height") == "720",
        "custom resolution feature switches add width and height");
  const auto mainClassPosition =
      std::find(args.begin(), args.end(), "example.Main");
  check(mainClassPosition != args.end() &&
            mainClassPosition + 1 != args.end() &&
            *(mainClassPosition + 1) == "--username",
        "game arguments follow the main class");
}

void testRejectsInheritedAndUnsafeVersions() {
  Json inherited = syntheticVersion();
  inherited["inheritsFrom"] = "parent-version";
  const Json inheritedPlan = fetchPlan(inherited);
  check(inheritedPlan["ok"] == false &&
            inheritedPlan["error"]["code"] == "unsupported_version",
        "inherited versions are rejected explicitly");

  Json traversal = syntheticVersion();
  traversal["libraries"][0]["downloads"]["artifact"]["path"] =
      "../outside.jar";
  const Json traversalPlan = fetchPlan(traversal);
  check(traversalPlan["ok"] == false &&
            traversalPlan["error"]["code"] == "unsafe_path",
        "artifact paths escaping the instance are rejected");
}

void testPublishNewFile() {
  const std::filesystem::path root = testTempRoot();
  const std::filesystem::path source = root / "source.bin";
  const std::filesystem::path second = root / "second.bin";
  const std::filesystem::path destination = root / "published" / "file.bin";
  writeFile(source, "first-content");
  writeFile(second, "second-content");

  const Json first =
      publish(source.string(), destination.string());
  check(first["ok"] == true, "new file publishes successfully");
  check(!std::filesystem::exists(source), "source is consumed on publish");
  check(readFile(destination) == "first-content",
        "published file contains the source bytes");

  const Json secondAttempt =
      publish(second.string(), destination.string());
  check(secondAttempt["ok"] == false &&
            secondAttempt["error"]["code"] == "destination_exists",
        "publishing over an existing file is refused");
  check(readFile(destination) == "first-content",
        "existing destination content is not modified");
  check(std::filesystem::exists(second),
        "a refused publish leaves the source untouched");

#if defined(_WIN32)
  // Stage on another drive (e.g. %TEMP% on C:, destination under E:) to
  // reproduce "MoveFileExW failed: Win32 error 17" (ERROR_NOT_SAME_DEVICE).
  // Skip quietly when only one volume exists.
  auto volumeSerial = [](const std::filesystem::path& path) -> DWORD {
    wchar_t volumePath[MAX_PATH] = {};
    if (GetVolumePathNameW(path.c_str(), volumePath, MAX_PATH) == 0) {
      return 0;
    }
    DWORD serial = 0;
    if (GetVolumeInformationW(volumePath, nullptr, 0, &serial, nullptr,
                              nullptr, nullptr, 0) == 0) {
      return 0;
    }
    return serial;
  };
  const DWORD destinationSerial = volumeSerial(root);
  std::filesystem::path otherVolumeDir;
  if (const char* temp = std::getenv("TEMP");
      temp != nullptr && destinationSerial != 0) {
    const std::filesystem::path tempPath(temp);
    if (volumeSerial(tempPath) != 0 &&
        volumeSerial(tempPath) != destinationSerial) {
      otherVolumeDir = tempPath;
    }
  }
  if (otherVolumeDir.empty() && destinationSerial != 0) {
    const DWORD drives = GetLogicalDrives();
    for (int letter = 0; letter < 26; ++letter) {
      if ((drives & (1u << letter)) == 0) {
        continue;
      }
      const std::string rootText = std::string(1, static_cast<char>('A' + letter)) + ":\\";
      std::error_code driveError;
      if (GetDriveTypeW(std::wstring(rootText.begin(), rootText.end()).c_str()) == DRIVE_FIXED &&
          std::filesystem::is_directory(rootText, driveError) &&
          volumeSerial(rootText) != 0 &&
          volumeSerial(rootText) != destinationSerial) {
        otherVolumeDir = rootText;
        break;
      }
    }
  }
  if (!otherVolumeDir.empty()) {
    const std::filesystem::path stagedSource =
        otherVolumeDir / "dopllon_cross_volume_source_test.bin";
    const std::filesystem::path crossDestination =
        root / "published" / "cross-volume.bin";
    try {
      writeFile(stagedSource, "cross-volume-content");
      const Json cross =
          publish(stagedSource.string(), crossDestination.string());
      check(cross["ok"] == true,
            "new file staged on another volume publishes");
      check(!std::filesystem::exists(stagedSource),
            "cross-volume publish consumes the source");
      check(readFile(crossDestination) == "cross-volume-content",
            "cross-volume publish preserves the bytes");
      writeFile(stagedSource, "CONFLICT");
      const Json conflict =
          publish(stagedSource.string(), crossDestination.string());
      check(conflict["ok"] == false &&
                conflict["error"]["code"] == "destination_exists",
            "cross-volume publish refuses an existing destination");
      check(readFile(crossDestination) == "cross-volume-content",
            "cross-volume conflict does not modify the destination");
      std::error_code ignored;
      std::filesystem::remove(stagedSource, ignored);
    } catch (...) {
      std::error_code ignored;
      std::filesystem::remove(stagedSource, ignored);
    }
  }
#endif

  std::filesystem::remove_all(root);
}

void testDetachedProcess() {
  const std::filesystem::path root = testTempRoot();
  const std::string logPath = (root / "game.log").string();
#if defined(_WIN32)
  const char* commandProcessor = std::getenv("ComSpec");
  const std::string executable =
      commandProcessor != nullptr ? commandProcessor : "C:\\Windows\\System32\\cmd.exe";
  const std::vector<std::string> arguments = {
      "/d", "/c", "ping", "-n", "3", "127.0.0.1"};
#else
  const std::string executable = "/bin/sh";
  const std::vector<std::string> arguments = {
      "-c", "sleep 1; echo dopllon-detached"};
#endif
  const Json started =
      startProcess(executable, arguments, root.string(), logPath);
  check(started["ok"] == true, "detached process starts");
  if (started["ok"] == true) {
    const std::int64_t pid = started["pid"].get<std::int64_t>();
    check(pid > 0, "started process has a positive PID");
    check(dopllon_process_alive(pid) == 1,
          "new detach process is observed as alive");
    bool exited = false;
    for (int attempt = 0; attempt < 80; ++attempt) {
      if (dopllon_process_alive(pid) == 0) {
        exited = true;
        break;
      }
      std::this_thread::sleep_for(std::chrono::milliseconds(100));
    }
    check(exited, "detached process exits on its own");
  }
  check(std::filesystem::exists(logPath),
        "redirected log file is created");
  if (std::filesystem::exists(logPath)) {
    check(!readFile(logPath).empty(),
          "detached process output reaches the log file");
  }
  check(dopllon_process_alive(0) == 0,
        "PID zero is never reported as alive");
  std::filesystem::remove_all(root);
}

struct TestCase {
  const char* name;
  void (*function)();
};

}  // namespace

int main() {
  const TestCase tests[] = {
      {"offline account", testOfflineAccount},
      {"latest Mojang fixture plan", testLatestFixturePlan},
      {"rules and install plan", testRulesAndPlan},
      {"launch argument construction", testLaunchConstruction},
      {"reject inherited and unsafe versions", testRejectsInheritedAndUnsafeVersions},
      {"publish new file without replacing", testPublishNewFile},
      {"detached process", testDetachedProcess},
  };
  for (const TestCase& test : tests) {
    const int failuresBefore = g_failures;
    try {
      test.function();
    } catch (const std::exception& error) {
      ++g_failures;
      std::cerr << "  EXCEPTION: " << error.what() << '\n';
    }
    std::cout << (g_failures == failuresBefore ? "[PASS] " : "[FAIL] ")
              << test.name << '\n';
  }
  std::cout << g_checks << " checks, " << g_failures << " failure(s)\n";
  return g_failures == 0 ? 0 : 1;
}
