// 25 维威胁空间特征 + 价值模型叶子评估。
// 特征定义必须与 Python 端 build_threat_data.py 完全一致。
#pragma once

#include <algorithm>

inline int evalMode = 0;   // 0 = 手写评估；1 = 价值模型
inline int maxDepth = 5;   // 迭代加深上限

namespace veval {

inline bool inside_(int r, int c) { return r >= 0 && r < 15 && c >= 0 && c < 15; }

inline void line_of(const Board& b, int r, int c, int dr, int dc, int side, int& L, int& E) {
    L = 1; E = 0;
    for (int sgn : {1, -1}) {
        int rr = r + dr * sgn, cc = c + dc * sgn;
        while (inside_(rr, cc) && b[rr * 15 + cc] == side) { ++L; rr += dr * sgn; cc += dc * sgn; }
        if (inside_(rr, cc) && b[rr * 15 + cc] == 0) ++E;
    }
}

inline int window_threats(const Board& b, int r, int c, int dr, int dc, int side, int want) {
    int cnt = 0;
    for (int start = -4; start <= 0; ++start) {
        bool ok = true; int mine = 0;
        for (int k = 0; k < 5; ++k) {
            int rr = r + dr * (start + k), cc = c + dc * (start + k);
            if (!inside_(rr, cc)) { ok = false; break; }
            int v = b[rr * 15 + cc];
            if (v == 3 - side) { ok = false; break; }
            if (v == side) ++mine;
        }
        if (ok && mine == want) ++cnt;
    }
    return cnt;
}

inline void move_profile(Board& b, int idx, int side, int& five, int& four, int& open4, int& open3) {
    five = four = open4 = open3 = 0;
    const int r = idx / 15, c = idx % 15;
    b[idx] = side;
    const int dirs[4][2] = {{1, 0}, {0, 1}, {1, 1}, {1, -1}};
    for (auto& d : dirs) {
        int L = 0, E = 0;
        line_of(b, r, c, d[0], d[1], side, L, E);
        if (L >= 5) { ++five; continue; }
        if (L == 4 && E == 2) { ++open4; ++four; continue; }
        if (L == 4 && E == 1) { ++four; continue; }
        if (window_threats(b, r, c, d[0], d[1], side, 4)) { ++four; continue; }
        if (L == 3 && E == 2) { ++open3; continue; }
        if (window_threats(b, r, c, d[0], d[1], side, 3)) ++open3;
    }
    b[idx] = 0;
}

inline void side_features(Board& b, int side, double* out7) {
    int win = 0, four = 0, open4 = 0, open3 = 0, dbl4 = 0, four3 = 0, dbl3 = 0;
    for (int i = 0; i < 225; ++i) {
        if (b[i]) continue;
        const int r = i / 15, c = i % 15;
        bool near = false;
        for (int dr = -2; dr <= 2 && !near; ++dr)
            for (int dc = -2; dc <= 2; ++dc) {
                int rr = r + dr, cc = c + dc;
                if (inside_(rr, cc) && b[rr * 15 + cc]) { near = true; break; }
            }
        if (!near) continue;
        int f5, f4, o4, o3;
        move_profile(b, i, side, f5, f4, o4, o3);
        win += (f5 > 0); four += (f4 > 0); open4 += (o4 > 0); open3 += (o3 > 0);
        dbl4 += (f4 >= 2); four3 += (f4 >= 1 && o3 >= 1); dbl3 += (o3 >= 2);
    }
    out7[0] = win; out7[1] = four; out7[2] = open4; out7[3] = open3;
    out7[4] = dbl4; out7[5] = four3; out7[6] = dbl3;
}

}  // namespace veval

inline int value_eval(const Board& b, int side) {
    using namespace veval;
    Board work = b;
    int stones = 0;
    for (int i = 0; i < 225; ++i) stones += (b[i] != 0);
    double me[7], op[7];
    side_features(work, side, me);
    side_features(work, 3 - side, op);

    double x[25];
    int cen_me = 0, cen_op = 0;
    for (int r = 4; r <= 10; ++r)
        for (int c = 4; c <= 10; ++c) {
            int v = b[r * 15 + c];
            cen_me += (v == side);
            cen_op += (v == 3 - side);
        }
    if (stones > 0) {
        x[0] = stones / 40.0;
        x[1] = (2.0 * std::count_if(b.begin(), b.end(), [&](int v) { return v == side; }) - stones) / 10.0;
    } else {
        x[0] = 0; x[1] = 0;
    }
    x[2] = cen_me / 49.0;
    x[3] = cen_op / 49.0;
    for (int k = 0; k < 7; ++k) {
        x[4 + k] = me[k];
        x[11 + k] = op[k];
        x[18 + k] = me[k] - op[k];
    }

    double s = 0.0;
    for (int t = 0; t < static_cast<int>(sizeof(value_model::roots) / sizeof(int)); ++t) {
        int ix = value_model::roots[t];
        while (value_model::nodes[ix].feature >= 0) {
            const auto& nd = value_model::nodes[ix];
            ix = x[nd.feature] <= nd.threshold ? nd.left : nd.right;
        }
        s += value_model::nodes[ix].value;
    }
    // 概率 → 与手写评估同量纲（±300000）
    return static_cast<int>(std::clamp((s - 0.5) * 400000.0, -290000.0, 290000.0));
}
