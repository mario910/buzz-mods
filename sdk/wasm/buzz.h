#pragma once
#include <stdint.h>
namespace buzz {
using byte = unsigned char;
inline byte *input() { return reinterpret_cast<byte *>(1u<<20); }
inline uint64_t result(const void *p, uint32_t n) {
    return (uint64_t(reinterpret_cast<uintptr_t>(p))<<32) | n;
}
}
#define BUZZ_RUN extern "C" __attribute__((export_name("buzz_run"))) uint64_t buzz_run(uint32_t size)
