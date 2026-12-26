// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

#ifndef DOPLLON_PROCESS_HPP
#define DOPLLON_PROCESS_HPP

#include "common.hpp"

#include <cstdint>

namespace dopllon {

/* Start a fully detached child and return {"ok": true, "pid": ...}. */
Json start_process(const Json& request);

/* True while a process with this PID is alive. */
bool process_alive(std::int64_t pid);

/* Atomically publish a new file. Never replaces an existing destination. */
Json publish_new_file(const Json& request);

}  // namespace dopllon

#endif  // DOPLLON_PROCESS_HPP
