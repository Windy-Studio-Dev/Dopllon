// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

#ifndef DOPLLON_CORE_H
#define DOPLLON_CORE_H

/*
 * Dopllon native core — stable C ABI for the Flutter/Dart layer.
 *
 * Every function that returns char* returns a heap-allocated UTF-8 JSON
 * document. The caller owns the result and must release it with
 * dopllon_free(). Results always contain an "ok" boolean; failures contain
 * {"ok": false, "error": {"code": "...", "message": "..."}}.
 */

#include <stdint.h>

#if defined(_WIN32)
#  if defined(DOPLLON_CORE_BUILD)
#    define DOPLLON_API __declspec(dllexport)
#  else
#    define DOPLLON_API __declspec(dllimport)
#  endif
#elif defined(__GNUC__) || defined(__clang__)
#  define DOPLLON_API __attribute__((visibility("default")))
#else
#  define DOPLLON_API
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* Static, NUL-terminated semantic version of the native core. Do not free. */
DOPLLON_API const char* dopllon_core_version(void);

/* Release a string returned by any dopllon_* function. NULL is ignored. */
DOPLLON_API void dopllon_free(char* text);

/* Deterministic offline Minecraft identity: UUID v3 from "OfflinePlayer:<name>". */
DOPLLON_API char* dopllon_offline_account(const char* username);

/*
 * Resolve a Minecraft version document into a read-only install plan.
 * Arguments: version JSON text, request JSON text.
 * Request: {"os": {"name", "version", "arch"}, "features": {...}} (all optional).
 */
DOPLLON_API char* dopllon_plan_minecraft(const char* version_json,
                                         const char* request_json);

/*
 * Build the JVM argument tail and game arguments for a Minecraft launch.
 * Arguments: version JSON text, request JSON text (paths, account, memory).
 */
DOPLLON_API char* dopllon_build_minecraft_launch(const char* version_json,
                                                 const char* request_json);

/*
 * Start a detached process. The child owns its redirected log handle and does
 * not depend on this process for stdio. Closing/crashing the launcher must not
 * terminate the child.
 * Request: {"executable", "arguments": [...], "workingDirectory", "logPath"}.
 */
DOPLLON_API char* dopllon_start_process(const char* request_json);

/* 1 when a live process with this PID is visible, otherwise 0. */
DOPLLON_API int dopllon_process_alive(int64_t pid);

/*
 * Atomically publish a new file without ever replacing an existing file.
 * Request: {"source", "destination"}. On success `source` is consumed.
 */
DOPLLON_API char* dopllon_publish_new_file(const char* request_json);

#ifdef __cplusplus
}
#endif

#endif /* DOPLLON_CORE_H */
