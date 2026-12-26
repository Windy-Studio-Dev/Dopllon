// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

#include "md5.hpp"

#include <cstring>
#include <vector>

namespace dopllon {
namespace {

constexpr std::array<std::uint32_t, 64> kRoundConstants = {
    0xd76aa478u, 0xe8c7b756u, 0x242070dbu, 0xc1bdceeeu, 0xf57c0fafu,
    0x4787c62au, 0xa8304613u, 0xfd469501u, 0x698098d8u, 0x8b44f7afu,
    0xffff5bb1u, 0x895cd7beu, 0x6b901122u, 0xfd987193u, 0xa679438eu,
    0x49b40821u, 0xf61e2562u, 0xc040b340u, 0x265e5a51u, 0xe9b6c7aau,
    0xd62f105du, 0x02441453u, 0xd8a1e681u, 0xe7d3fbc8u, 0x21e1cde6u,
    0xc33707d6u, 0xf4d50d87u, 0x455a14edu, 0xa9e3e905u, 0xfcefa3f8u,
    0x676f02d9u, 0x8d2a4c8au, 0xfffa3942u, 0x8771f681u, 0x6d9d6122u,
    0xfde5380cu, 0xa4beea44u, 0x4bdecfa9u, 0xf6bb4b60u, 0xbebfbc70u,
    0x289b7ec6u, 0xeaa127fau, 0xd4ef3085u, 0x04881d05u, 0xd9d4d039u,
    0xe6db99e5u, 0x1fa27cf8u, 0xc4ac5665u, 0xf4292244u, 0x432aff97u,
    0xab9423a7u, 0xfc93a039u, 0x655b59c3u, 0x8f0ccc92u, 0xffeff47du,
    0x85845dd1u, 0x6fa87e4fu, 0xfe2ce6e0u, 0xa3014314u, 0x4e0811a1u,
    0xf7537e82u, 0xbd3af235u, 0x2ad7d2bbu, 0xeb86d391u};

constexpr std::array<std::uint32_t, 64> kShifts = {
    7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
    5, 9,  14, 20, 5, 9,  14, 20, 5, 9,  14, 20, 5, 9,  14, 20,
    4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
    6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21};

std::uint32_t rotate_left(const std::uint32_t value, std::uint32_t amount) {
  return (value << amount) | (value >> (32u - amount));
}

}  // namespace

std::array<std::uint8_t, 16> md5(std::string_view input) {
  std::vector<std::uint8_t> message(input.begin(), input.end());
  const std::uint64_t bit_length =
      static_cast<std::uint64_t>(message.size()) * 8u;
  message.push_back(0x80u);
  while (message.size() % 64u != 56u) {
    message.push_back(0u);
  }
  for (int index = 0; index < 8; ++index) {
    message.push_back(
        static_cast<std::uint8_t>((bit_length >> (index * 8)) & 0xffu));
  }

  std::uint32_t a0 = 0x67452301u;
  std::uint32_t b0 = 0xefcdab89u;
  std::uint32_t c0 = 0x98badcfeu;
  std::uint32_t d0 = 0x10325476u;

  for (std::size_t offset = 0; offset < message.size(); offset += 64u) {
    std::uint32_t words[16] = {};
    for (std::size_t word = 0; word < 16; ++word) {
      const std::size_t base = offset + word * 4u;
      words[word] =
          static_cast<std::uint32_t>(message[base]) |
          (static_cast<std::uint32_t>(message[base + 1]) << 8) |
          (static_cast<std::uint32_t>(message[base + 2]) << 16) |
          (static_cast<std::uint32_t>(message[base + 3]) << 24);
    }

    std::uint32_t a = a0;
    std::uint32_t b = b0;
    std::uint32_t c = c0;
    std::uint32_t d = d0;
    for (std::uint32_t index = 0; index < 64; ++index) {
      std::uint32_t f = 0;
      std::uint32_t g = 0;
      if (index < 16) {
        f = (b & c) | (~b & d);
        g = index;
      } else if (index < 32) {
        f = (d & b) | (~d & c);
        g = (5u * index + 1u) % 16u;
      } else if (index < 48) {
        f = b ^ c ^ d;
        g = (3u * index + 5u) % 16u;
      } else {
        f = c ^ (b | ~d);
        g = (7u * index) % 16u;
      }
      const std::uint32_t next =
          b + rotate_left(a + f + kRoundConstants[index] + words[g],
                          kShifts[index]);
      a = d;
      d = c;
      c = b;
      b = next;
    }
    a0 += a;
    b0 += b;
    c0 += c;
    d0 += d;
  }

  std::array<std::uint8_t, 16> digest{};
  const std::uint32_t words[4] = {a0, b0, c0, d0};
  for (std::size_t word = 0; word < 4; ++word) {
    for (std::size_t byte = 0; byte < 4; ++byte) {
      digest[word * 4u + byte] =
          static_cast<std::uint8_t>((words[word] >> (8u * byte)) & 0xffu);
    }
  }
  return digest;
}

}  // namespace dopllon
