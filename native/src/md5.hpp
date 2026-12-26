// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

#ifndef DOPLLON_MD5_HPP
#define DOPLLON_MD5_HPP

#include <array>
#include <cstdint>
#include <string>
#include <string_view>

namespace dopllon {

std::array<std::uint8_t, 16> md5(std::string_view input);

}  // namespace dopllon

#endif  // DOPLLON_MD5_HPP
