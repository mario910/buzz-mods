#pragma once
#include "buzz.h"
using namespace buzz;
using U = uint32_t;
using Wide = uint64_t;
static void check(bool valid) {
    if (!valid)
        __builtin_trap();
}
static U align(U n, U a = 16) { return (n + a - 1) & ~(a - 1); }
struct Buffer {
    byte *ptr;
    U n;
    byte *at(U p, U len = 1) const {
        check(p <= n && len <= n - p);
        return ptr + p;
    }
    Buffer slice(U p, U len) const { return {at(p, len), len}; }
    Buffer tail(U p) const { return slice(p, n - p); }
    U b(U p) const { return *at(p); }
    U h(U p) const { return b(p) * 256 + b(p + 1); }
    U u(U p) const { return h(p) * 65536 + h(p + 2); }
    float f(U p) const { return __builtin_bit_cast(float, u(p)); }
    void B(U p, U x) { *at(p) = x; }
    void H(U p, U x) {
        B(p, x >> 8);
        B(p + 1, x);
    }
    void W(U p, U x) {
        H(p, x >> 16);
        H(p + 2, x);
    }
    void F(U p, float x) { W(p, __builtin_bit_cast(U, x)); }
    void copy(U p, Buffer x, U src, U len) {
        auto dst = at(p, len), s = x.at(src, len);
        for (U j = 0; j < len; j++)
            dst[j] = s[j];
    }
};
