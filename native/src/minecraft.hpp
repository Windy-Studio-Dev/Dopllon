// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

#ifndef DOPLLON_MINECRAFT_HPP
#define DOPLLON_MINECRAFT_HPP

#include "common.hpp"

#include <map>
#include <string>

namespace dopllon::minecraft {

struct OsTarget {
  std::string name = "windows";
  std::string version = "10.0";
  std::string arch = "x64";
};

struct Context {
  OsTarget os;
  std::map<std::string, bool> features;
};

OsTarget host_os();

/* Pure functions over a Minecraft version JSON document. No network or disk
 * access happens here: the Flutter layer owns I/O and integrity checks. */
Json plan_install(const std::string& version_json, const Json& request);
Json build_launch(const std::string& version_json, const Json& request);

}  // namespace dopllon::minecraft

#endif  // DOPLLON_MINECRAFT_HPP
