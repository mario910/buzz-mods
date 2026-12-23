// EA03 sampling and retargeting. Adapted from eftsev's edgeclip, bombfit
// and bomb_build2 (MIT). No animation data is embedded in the converter.
#include "buffer.h"
constexpr U joints = 96, users = 48, frames = 320;
static float absf(float a) { return __builtin_fabsf(a); }
static float clamp(float a) { return a < 0 ? 0 : a > 1 ? 1 : a; }
struct V {
    float x, y, z;
    V operator+(V v) const { return {x + v.x, y + v.y, z + v.z}; }
    V operator-(V v) const { return {x - v.x, y - v.y, z - v.z}; }
    V operator*(float s) const { return {s * x, s * y, s * z}; }
    float dot(V v) const { return x * v.x + y * v.y + z * v.z; }
    V cross(V v) const { return {y * v.z - z * v.y, z * v.x - x * v.z, x * v.y - y * v.x}; }
    float length() const { return __builtin_sqrtf(dot(*this)); }
    V unit() const {
        float l = length();
        return l > 1e-6f ? *this * (1 / l) : V{};
    }
};
struct Q {
    V v;
    float w;
    Q inverse() const { return {v * (-1), w}; }
    Q unit() const {
        float l = __builtin_sqrtf(w * w + v.dot(v));
        return l > 1e-6f ? Q{v * (1 / l), w / l} : Q{{}, 1};
    }
    Q operator*(Q b) const { return {v * b.w + b.v * w + v.cross(b.v), w * b.w - v.dot(b.v)}; }
    V rotate(V p) const {
        V d = v.cross(p) * 2;
        return p + d * w + v.cross(d);
    }
    static Q read(Buffer b, U p) {
        Wide bits = (Wide(b.h(p)) << 32) | b.u(p + 2);
        float a[4] = {}, sum = 0;
        U ix = bits & 3, shift = 32;
        for (U j = 0; j < 4; j++)
            if (ix != j) {
                a[j] = (float((bits >> shift) & 32767) / 32767 * 2 - 1) * 0.70710678f;
                shift -= 15;
                sum += a[j] * a[j];
            }
        a[ix] = __builtin_sqrtf(clamp(1 - sum));
        return {{a[0], a[1], a[2]}, a[3]};
    }
    void write(Buffer b, U p) const {
        float a[] = {v.x, v.y, v.z, w};
        U ix = 0, shift = 32;
        for (U j = 1; j < 4; j++)
            if (absf(a[j]) > absf(a[ix]))
                ix = j;
        Wide bits = ix;
        for (U j = 0; j < 4; j++)
            if (ix != j) {
                float t = clamp(0.5f + a[j] * (a[ix] < 0 ? -0.70710678f : 0.70710678f));
                bits |= Wide(t * 32767 + 0.5f) << shift;
                shift -= 15;
            }
        b.H(p, bits >> 32);
        b.W(p + 2, U(bits));
    }
};
static V xyz(Buffer b, U p) { return {b.f(p), b.f(p + 4), b.f(p + 8)}; }
struct Pose {
    Q q;
    V t;
    Pose operator*(Pose b) const { return {(q * b.q).unit(), t + q.rotate(b.t)}; }
};
struct Skeleton {
    U n, nu, parent[joints], name[joints], user[users];
    Pose local[joints], world[joints];
    void read(Buffer b) {
        n = b.h(12);
        nu = b.h(14);
        check(b.u(0) == 0x45533031 && n && n <= joints && nu <= users);
        for (U i = 0; i < n; i++) {
            U p = 20 + b.u(20) + 48 * i;
            name[i] = b.u(b.u(4) + 4 * i);
            parent[i] = b.h(24 + b.u(24) + 2 * i);
            check(parent[i] == 65535 || parent[i] < i);
            local[i] = {Q{xyz(b, p), b.f(p + 12)}.unit(), xyz(b, p + 16)};
            world[i] = compose(i, world, local[i]);
        }
        for (U i = 0; i < nu; i++)
            user[i] = b.u(32 + b.u(32) + 4 * i);
    }
    Pose compose(U i, const Pose *poses, Pose v) const { return parent[i] < i ? poses[parent[i]] * v : v; }
};
struct Track {
    Q r[frames];
    V t[frames];
};
struct Motion {
    Track pose[joints];
    float morph[users][frames];
    bool moves[joints], active[users];
    U n;
    void read(Buffer b, Skeleton &sk) {
        n = b.h(16);
        check(b.u(0) == 0x45413033 && n && n <= frames && b.h(14) == sk.n);
        for (U j = 0; j < sk.n; j++)
            for (U i = 0; i < n; i++) {
                pose[j].r[i] = sk.local[j].q;
                pose[j].t[i] = sk.local[j].t;
            }
        U at = 96, ptr[6], count[8], list[8];
        for (U k = 0; k < 6; k++)
            ptr[k] = 52 + 4 * k + b.u(52 + 4 * k);
        U total = 0;
        for (U k = 0; k < 8; k++) {
            count[k] = b.h(22 + 2 * k);
            list[k] = at;
            check(count[k] <= joints && (k % 4 != 2 || !count[k]));
            at += 2 * align(count[k], k ? 4 : 8);
            if (k >= 4)
                total += count[k];
        }
        // Decode keys, filling gaps by shortest-path normalized interpolation.
        U prev[8][joints] = {};
        auto key = [&](U k, U i, U p, U f) {
            U j = b.h(list[k] + 2 * i), a = prev[k][i];
            check(j < (k % 4 == 3 ? sk.nu : sk.n) && f < n && a <= f);
            float step = f > a ? 1.f / (f - a) : 0;
            if (k % 4 == 0) {
                Q q = Q::read(b, p), o = pose[j].r[a];
                if (q.w * o.w + q.v.dot(o.v) < 0)
                    q = {q.v * (-1), -q.w};
                for (U l = a + 1; l < f; l++) {
                    float t = (l - a) * step;
                    pose[j].r[l] = Q{o.v * (1 - t) + q.v * t, o.w * (1 - t) + q.w * t}.unit();
                }
                pose[j].r[f] = q;
            } else if (k % 4 == 1) {
                V v = xyz(b, p), o = pose[j].t[a];
                for (U l = a + 1; l < f; l++)
                    pose[j].t[l] = o + (v - o) * ((l - a) * step);
                pose[j].t[f] = v;
                moves[j] = true;
            } else {
                float v = b.f(p), o = morph[j][a];
                for (U l = a + 1; l < f; l++)
                    morph[j][l] = o + (v - o) * ((l - a) * step);
                morph[j][f] = v;
                active[j] = true;
            }
            prev[k][i] = f;
        };
        U width[] = {6, 12, 12, 4};
        for (U k = 0; k < 4; k++)
            for (U i = 0; i < count[k]; i++) {
                key(k, i, ptr[k + 2] + i * width[k], 0);
                key(k, i, ptr[k + 2] + i * width[k], n - 1);
            }
        U next = 0;
        for (U set = 0; set < b.h(18); set++) {
            U start = b.h(ptr[1] + 4 * set), len = b.h(ptr[1] + 4 * set + 2);
            check(next == start && start + len < n);
            next = start + len + 1;
            U row = b.u(ptr[0] + 8 * set + 4), pos = row + 16;
            for (U k = 0; k < 4; k++) {
                for (U i = 0; i < count[k + 4]; i++)
                    key(k + 4, i, pos + i * width[k], start);
                pos += b.h(row + 2 * k);
            }
            U mask = pos, bit = 0;
            pos += (total * len + 7) / 8;
            for (U k = 0; k < 4; k++) {
                U cursor = pos;
                for (U i = 0; i < count[k + 4]; i++)
                    for (U f = 0; f < len; f++, bit++) {
                        if (b.b(mask + bit / 8) & (128 >> (bit & 7))) {
                            key(k + 4, i, cursor, start + 1 + f);
                            cursor += width[k];
                        }
                    }
                pos += b.h(row + 8 + 2 * k);
                check(cursor <= pos);
            }
        }
        check(next == n);
    }
};

// Encode uniform intervals with one final singleton frame set. The next
// base pose participates in the DMA transfer and must fit the 8 KiB buffer.
static U encode(Buffer out, Buffer original, Motion &m, const Skeleton &s, const int *source,
                const int *face) {
    U nr = 0, nt = 0, nu = 0, rot[joints], trans[joints], user[users];
    for (U j = 0; j < s.n; j++)
        if (source[j] >= 0) {
            rot[nr++] = j;
            if (m.moves[j])
                trans[nt++] = j;
        }
    for (U j = 0; j < s.nu; j++)
        if (face[j] >= 0 && m.active[j])
            user[nu++] = j;
    U channel = nr + nt + nu, stride = m.n > 130 ? 2 : 1, span = 9 * stride;
    U sets = (m.n - 2 + span) / span + 1;
    check(m.n > 1);
    out.copy(0, original, 0, 96);
    out.H(14, s.n);
    out.H(18, sets);
    for (U j = 0; j < 8; j++)
        out.H(22 + j * 2, 0);
    U pos = 96;
    auto list = [&](U kind, U *indices, U count, U pad) {
        out.H(30 + kind * 2, count);
        for (U i = 0; i < align(count, 4); i++, pos += 2)
            out.H(pos, i < count ? indices[i] : pad);
    };
    list(0, rot, nr, s.n);
    list(1, trans, nt, s.n);
    list(3, user, nu, s.nu);
    U dma = align(pos), info = dma + sets * 8, header = align(info + sets * 4);
    check(header <= 0x3c0);
    out.H(12, header);
    out.W(52, dma - 52);
    out.W(56, info - 56);
    for (U i = 60; i <= 72; i += 4)
        out.W(i, dma - i);
    pos = header;
    if (original.u(40)) {
        auto w = original.slice(original.u(48), original.u(40));
        U size = align(s.n + s.nu);
        out.W(40, size);
        out.W(48, pos);
        for (U i = 0; i < s.n; i++)
            out.B(pos + i, source[i] < 0 ? 255 : w.b(source[i]));
        for (U i = 0; i < s.nu; i++)
            out.B(pos + s.n + i, face[i] < 0 ? 255 : w.b(original.h(14) + face[i]));
        pos += size;
    } else {
        out.W(40, 0);
        out.W(48, 0);
    }
    U base = align(align(16 + nr * 6 + nt * 12, 4) + nu * 4);
    for (U i = 0; i < sets; i++) {
        U f = i + 1 == sets ? m.n - 1 : i * span;
        U next = i + 2 >= sets ? m.n - 1 : f + span;
        U len = next > f ? next - f - 1 : 0;
        out.H(info + i * 4, f);
        out.H(info + i * 4 + 2, len);
        U row = pos;
        pos += 16;
        // Channel-major transform and facial expression streams.
        auto write = [&](U start, U end, U step, U h) {
            U begin = pos;
            for (U r = 0; r < nr; r++)
                for (U l = start; l < end; l += step) {
                    m.pose[rot[r]].r[l].write(out, pos);
                    pos += 6;
                }
            out.H(h, pos - begin);
            begin = pos;
            for (U t = 0; t < nt; t++)
                for (U l = start; l < end; l += step) {
                    V v = m.pose[trans[t]].t[l];
                    out.F(pos, v.x);
                    out.F(pos + 4, v.y);
                    out.F(pos + 8, v.z);
                    pos += 12;
                }
            out.H(h + 2, pos - begin);
            out.H(h + 4, align(pos, 4) - pos);
            pos = align(pos, 4);
            begin = pos;
            for (U k = 0; k < nu; k++)
                for (U l = start; l < end; l += step) {
                    out.F(pos, m.morph[user[k]][l]);
                    pos += 4;
                }
            if (h == row + 8)
                pos = align(pos);
            out.H(h + 6, pos - begin);
        };
        write(f, f + 1, 1, row);
        for (U k = 0; k < channel; k++)
            for (U j = stride; j <= len; j += stride) {
                U b = k * len + j - 1;
                *out.at(pos + b / 8) |= 128 >> (b % 8);
            }
        pos += (channel * len + 7) / 8;
        write(f + stride, next, stride, row + 8);
        check(pos - row + base <= 7680);
        out.W(dma + 8 * i, i + 1 == sets ? 0 : pos - row + base);
        out.W(dma + 8 * i + 4, row);
    }
    return pos;
}

// Matching axes by bind pose works for most contestants. Vampire has a
// different hierarchy and rest pose, so correct the bone directions in world space.
static Q correction(V a, V b) {
    a = a.unit();
    b = b.unit();
    return Q{a.cross(b), 1 + a.dot(b)}.unit();
}
// Resolve the two links on either side of the elbow analytically, keeping
// twist bones in place. Preserve the wrist orientation in world space.
static void reach(const Skeleton &s, Motion &motion, U f, const Pose *w, U wrist, V goal, bool vampire,
                  const int *mapped) {
    U chain[6] = {wrist};
    for (U i = 1; i < (vampire ? 5u : 6u); i++) {
        chain[i] = s.parent[chain[i - 1]];
        check(chain[i] < s.n);
    }
    U elbow = chain[2], upper = chain[vampire ? 3 : 4];
    if (mapped[upper] < 0 || mapped[elbow] < 0 || mapped[wrist] < 0)
        return;
    V shoulder = w[upper].t, bend = w[elbow].t, palm = w[wrist].t;
    float a = (bend - shoulder).length(), b = (palm - bend).length();
    if (a < 1 || b < 1)
        return;
    V direction = (goal - shoulder).unit();
    float distance = (goal - shoulder).length();
    if (distance < 1)
        return;
    distance = absf(a - b) + 0.01f +
               clamp((distance - absf(a - b)) / (a + b - absf(a - b))) * (a + b - absf(a - b) - 0.02f);
    float along = (a * a + distance * distance - b * b) / (2 * distance);
    V axis = bend - shoulder;
    V normal = axis - direction * axis.dot(direction);
    if (normal.length() < 0.01f)
        return;
    V e = shoulder + direction * along + normal.unit() * __builtin_sqrtf(absf(a * a - along * along));
    Q first = correction(axis, e - shoulder);
    Q second = correction(palm - bend, shoulder + direction * distance - e);
    auto rotate = [&](U j, Q parent, Q world) {
        motion.pose[j].r[f] = (w[s.parent[j]].q.inverse() * parent.inverse() * world * w[j].q).unit();
    };
    rotate(upper, Q{{}, 1}, first);
    rotate(elbow, first, second);
    rotate(wrist, second, Q{{}, 1});
}
static void retarget(Skeleton &d, Skeleton &t, Motion &body, Motion &target, Motion &bomb, Buffer map,
                     U phase, int *from, int *usersFrom) {
    bool custom = map.n != 0;
    for (U j = 0; j < t.n; j++) {
        from[j] = -1;
        if (custom) {
            for (U k = 0; k < map.n; k += 2)
                if (map.b(k + 1) == j)
                    from[j] = int(map.b(k));
        } else {
            for (U k = 0; k < d.n; k++)
                if (t.name[j] == d.name[k])
                    from[j] = int(k);
        }
        check(from[j] < int(d.n));
    }
    check(from[1] == 0);
    for (U j = 0; j < t.nu; j++) {
        usersFrom[j] = -1;
        for (U k = 0; k < d.nu; k++)
            if (d.user[k] == t.user[j]) {
                usersFrom[j] = int(k);
                target.active[j] = body.active[k];
                for (U f = 0; f < body.n; f++)
                    target.morph[j][f] = body.morph[k][f];
                break;
            }
    }
    Q adjust[joints];
    U hands[2] = {}, root = 1;
    float side[2] = {};
    for (U j = 0; j < t.n; j++) {
        U p = t.parent[j];
        adjust[j] = p < j ? adjust[p] : Q{{}, 1};
        if (from[j] < 0)
            continue;
        U src = from[j], kids = 0, child = 0;
        for (U k = j + 1; k < t.n; k++)
            if (from[k] >= 0) {
                U a = t.parent[k];
                while (a > j && a < t.n && from[a] < 0)
                    a = t.parent[a];
                if (a == j) {
                    kids++;
                    child = k;
                }
            }
        if (custom && kids == 1)
            adjust[j] = correction(t.world[child].t - t.world[j].t, d.world[from[child]].t - d.world[src].t);
        U branches = 0;
        for (U k = src + 1; k < d.n; k++)
            if (d.parent[k] == src)
                branches++;
        float x = d.world[src].t.x;
        if (branches >= 4 && absf(x) > side[x > 0]) {
            hands[x > 0] = j;
            side[x > 0] = absf(x);
        }
    }
    check(hands[0] && hands[1]);
    float ratio = t.world[root].t.z / d.world[0].t.z;
    check(ratio > 0.5f && ratio < 2);
    target.n = body.n;
    check(bomb.n <= body.n);
    U lag = phase == 3 ? body.n - bomb.n : 0;
    V offsets[frames] = {};
    // Keep motion deltas in the same frame space as the prop. Reduce the
    // residual at the wrists after smoothing the two-handed trajectory.
    V grips[2][frames] = {};
    float contact[2][frames] = {};
    for (U f = 0; f < body.n; f++) {
        Pose dw[joints], tw[joints];
        for (U j = 0; j < d.n; j++)
            dw[j] = d.compose(j, dw, {body.pose[j].r[f], body.pose[j].t[f]});
        for (U j = 0; j < t.n; j++) {
            Pose v = t.local[j];
            if (from[j] >= 0) {
                U k = from[j];
                if (custom) {
                    Q world = dw[k].q * d.world[k].q.inverse() * adjust[j] * t.world[j].q;
                    v.q = t.parent[j] < j ? tw[t.parent[j]].q.inverse() * world : world;
                } else
                    v.q = v.q * d.local[k].q.inverse() * body.pose[k].r[f];
                v.q = v.q.unit();
                if (body.moves[k] && (!custom || j == root)) {
                    v.t = v.t + (body.pose[k].t[f] - d.local[k].t) * (j == root ? ratio : 1.f);
                    target.moves[j] = true;
                }
                target.pose[j].r[f] = v.q;
                target.pose[j].t[f] = v.t;
            }
            tw[j] = t.compose(j, tw, v);
        }
        if (f < lag || f - lag >= bomb.n)
            continue;
        U b = f - lag;
        V ball = bomb.pose[0].t[b], offset = {};
        float weight = 0;
        for (U hand : hands) {
            Pose a = dw[from[hand]], z = tw[hand];
            V arm = ball - a.t;
            float w = clamp((34 - arm.length()) / 14);
            // Follow local grip while the hand is close. Preserve ballistic
            // motion in free flight and pin the cross-player transfer frames.
            Q turn = z.q * a.q.inverse();
            if (custom)
                turn = z.q * t.world[hand].q.inverse() * adjust[hand].inverse() * d.world[from[hand]].q *
                       a.q.inverse();
            U sideIndex = hand == hands[1];
            grips[sideIndex][b] = turn.rotate(arm);
            contact[sideIndex][b] = w;
            offset = offset + (z.t + grips[sideIndex][b] - ball) * w;
            weight += w;
        }
        offsets[b] = offset * (weight > 1 ? 1 / weight : 1);
    }
    for (U f = 0; f < bomb.n; f++) {
        float blend = 1;
        if (phase == 0 || phase == 3)
            blend = clamp(f / 5.f);
        if (phase == 4 || phase == 6)
            blend = clamp((bomb.n - 1 - f) / 5.f);
        V smooth = (offsets[f] * 2 + offsets[f ? f - 1 : f] + offsets[f + 1 < bomb.n ? f + 1 : f]) * 0.25f;
        V point = bomb.pose[0].t[f] + smooth * blend;
        bomb.pose[0].t[f] = point;
        Pose world[joints];
        U frame = f + lag;
        for (U j = 0; j < t.n; j++) {
            Pose v = t.local[j];
            if (from[j] >= 0)
                v = {target.pose[j].r[frame], target.pose[j].t[frame]};
            world[j] = t.compose(j, world, v);
        }
        for (U i = 0; i < 2; i++) {
            float amount = contact[i][f] * blend;
            if (amount <= 0)
                continue;
            U hand = hands[i];
            V residual = point - grips[i][f] - world[hand].t;
            float size = residual.length();
            if (size > 12)
                amount *= 12 / size;
            reach(t, target, frame, world, hand, world[hand].t + residual * amount, custom, from);
        }
    }
}
BUZZ_RUN {
    // The host creates zeroed memory per call. Keep large sampled tracks
    // above the 24 MiB input window, separate from the stack and output.
    static_assert(sizeof(Motion) * 3 < (6u << 20));
    Motion *scratch = reinterpret_cast<Motion *>(26u << 20);
    Motion &body = scratch[0], &target = scratch[1], &prop = scratch[2];
    Buffer in{buzz::input(), size}, out{reinterpret_cast<byte *>(32u << 20), 32u << 20};
    U pos = 1;
    auto next = [&]() {
        U n = in.u(pos);
        auto part = in.slice(pos + 4, n);
        pos += 4 + n;
        return part;
    };
    Skeleton d, t, p;
    d.read(next());
    t.read(next());
    auto original = next(), item = next(), secondary = next();
    body.read(original, d);
    if (item.n) {
        p.read(secondary);
        check(p.n == 1 && !p.nu);
        prop.read(item, p);
    }
    int from[joints], face[users];
    retarget(d, t, body, target, prop, in.tail(pos), in.b(0), from, face);
    auto resultData = out.tail(4);
    U n = encode(resultData, original, target, t, from, face);
    out.W(0, n);
    if (item.n) {
        int single = 0;
        n += encode(resultData.tail(n), item, prop, p, &single, nullptr);
    }
    return result(out.ptr, n + 4);
}
