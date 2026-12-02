"""威胁空间特征：五子棋棋力真正来自"谁能先造出无法同时防住的威胁"。

每个局面，对双方各算一组"这一手能造出什么"的特征：
  - 立即成五点、能造活四的点、能造冲四的点、能造活三的点
  - 单手里能同时造出几个四 / 几个活三（双威胁）
  - 双向四、四三组合的点数
再拼上基础静态量（连子、活三、四、中心、邻接）。
"""
import json
import sys
from pathlib import Path

N = 15
DIRS = ((1, 0), (0, 1), (1, 1), (1, -1))


def inside(r, c):
    return 0 <= r < N and 0 <= c < N


def line_of(b, r, c, dr, dc, side):
    """在 (r,c) 落 side 子后，该方向的连子长度与两端开放数。"""
    length = 1
    open_ends = 0
    for sgn in (1, -1):
        rr, cc = r + dr * sgn, c + dc * sgn
        while inside(rr, cc) and b[rr * N + cc] == side:
            length += 1
            rr += dr * sgn
            cc += dc * sgn
        if inside(rr, cc) and b[rr * N + cc] == 0:
            open_ends += 1
    return length, open_ends


def window_threats(b, r, c, dr, dc, side, want):
    """包含 (r,c) 的 5 格窗口里，恰有 want 个 side 子且无对方子的窗口数（抓跳四/跳三）。"""
    cnt = 0
    for start in range(-4, 1):
        cells = []
        ok = True
        for k in range(5):
            rr, cc = r + dr * (start + k), c + dc * (start + k)
            if not inside(rr, cc):
                ok = False
                break
            cells.append(b[rr * N + cc])
        if not ok:
            continue
        mine = 0
        bad = False
        for v in cells:
            if v == 3 - side:
                bad = True
                break
            if v == side:
                mine += 1
        if bad:
            continue
        if mine == want:  # 落子后本格已是 side，故 want 含这一子
            cnt += 1
    return cnt


def move_profile(b, idx, side):
    """在这个空点落 side 子，能造出什么。"""
    r, c = divmod(idx, N)
    b[idx] = side
    five = four = open4 = open3 = 0
    for dr, dc in DIRS:
        L, E = line_of(b, r, c, dr, dc, side)
        if L >= 5:
            five += 1
            continue
        if L == 4 and E == 2:
            open4 += 1
            four += 1
            continue
        if L == 4 and E == 1:
            four += 1
            continue
        # 跳型用窗口兜底
        w4 = window_threats(b, r, c, dr, dc, side, 4)
        if w4:
            four += 1
            continue
        if L == 3 and E == 2:
            open3 += 1
            continue
        if window_threats(b, r, c, dr, dc, side, 3):
            open3 += 1
    b[idx] = 0
    return five, four, open4, open3


def side_features(b, side):
    pts = [i for i in range(N * N) if b[i] == 0 and near_stone(b, i)]
    win = four = open4 = open3 = dbl4 = four3 = dbl3 = 0
    for i in pts:
        f, fo, o4, o3 = move_profile(b, i, side)
        win += f > 0
        four += fo > 0
        open4 += o4 > 0
        open3 += o3 > 0
        if fo >= 2:
            dbl4 += 1
        if fo >= 1 and o3 >= 1:
            four3 += 1
        if o3 >= 2:
            dbl3 += 1
    return [win, four, open4, open3, dbl4, four3, dbl3]


def near_stone(b, i):
    r, c = divmod(i, N)
    for dr in (-2, -1, 0, 1, 2):
        for dc in (-2, -1, 0, 1, 2):
            rr, cc = r + dr, c + dc
            if inside(rr, cc) and b[rr * N + cc]:
                return True
    return False


def static_features(b, side, ply):
    op = 3 - side
    diff = sum(1 for v in b if v == side) - sum(1 for v in b if v == op)
    cen = [(r, c) for r in range(4, 11) for c in range(4, 11)]
    cm = sum(1 for r, c in cen if b[r * N + c] == side)
    co = sum(1 for r, c in cen if b[r * N + c] == op)
    return [ply / 40.0, diff / 10.0, cm / 49.0, co / 49.0]


def board_at(moves, upto):
    b = [0] * (N * N)
    for k in range(upto):
        b[moves[k]] = 1 if k % 2 == 0 else 2
    return b


def main(src, out):
    rows = []
    for line in Path(src).read_text().splitlines():
        g = json.loads(line)
        mv, w = g["moves"], g["winner"]
        if w == 0:
            continue
        for ply in range(6, min(len(mv), 30)):
            b = board_at(mv, ply)
            side = 1 if ply % 2 == 0 else 2
            me = side_features(b, side)
            op = side_features(b, 3 - side)
            diff = [a - o for a, o in zip(me, op)]
            f = static_features(b, side, ply) + me + op + diff
            rows.append({"gid": g["game"], "ply": ply, "side": side, "feat": f,
                         "y": 1 if w == side else 0})
    with open(out, "w") as fh:
        for r in rows:
            fh.write(json.dumps(r) + "\n")
    print(f"positions={len(rows)} dim={len(rows[0]['feat']) if rows else 0} -> {out}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
