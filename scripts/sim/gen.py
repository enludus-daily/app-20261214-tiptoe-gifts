"""ステージを作って選ぶ：解けて（幅優先）、見張りを無視した道では見つかる（最短の手数が増える）ものだけ。
python3 scripts/sim/gen.py → scripts/sim/stages.json"""
import json, random, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from rules import Stage, DIRS, WALKABLE

W, H = 7, 9


def make_layout(rng, pillows):
    g = [["." for _ in range(W)] for _ in range(H)]
    # 横の壁（1〜2 か所の戸）
    r = rng.randint(3, 5)
    for x in range(W):
        g[r][x] = "#"
    doors = rng.sample(range(W), rng.choice([1, 2]))
    for d in doors:
        g[r][d] = "."
    # 上と下に縦の壁（戸 1 つ）を置くことがある
    for (y0, y1) in ((0, r - 1), (r + 1, H - 1)):
        if rng.random() < 0.7 and y1 - y0 >= 1:
            c = rng.randint(2, 4)
            for y in range(y0, y1 + 1):
                g[y][c] = "#"
            g[rng.randint(y0, y1)][c] = "."
    # 煙突（上の段の端）
    cands = [(x, 0) for x in range(W) if g[0][x] == "."]
    cx, cy = rng.choice(cands)
    g[cy][cx] = "C"
    # ベッド（下の段）：B を 2 つ縦に、枕元 P を横に
    placed = 0
    tries = 0
    while placed < pillows and tries < 200:
        tries += 1
        bx, by = rng.randint(0, W - 1), rng.randint(r + 1, H - 2)
        if g[by][bx] != "." or g[by + 1][bx] != ".":
            continue
        side = rng.choice([-1, 1])
        px = bx + side
        if not (0 <= px < W) or g[by][px] != ".":
            continue
        g[by][bx] = "B"; g[by + 1][bx] = "B"; g[by][px] = "P"
        placed += 1
    if placed < pillows:
        return None
    # 家具
    def free_cells():
        return [(x, y) for y in range(H) for x in range(W) if g[y][x] == "."]
    for ch, n in (("S", rng.randint(1, 3)), ("T", rng.randint(0, 2)), ("K", rng.randint(0, 2)), ("=", rng.randint(0, 3))):
        for _ in range(n):
            fc = free_cells()
            if not fc:
                break
            x, y = rng.choice(fc)
            g[y][x] = ch
    return ["".join(row) for row in g]


def loop_cells(rng, rows, blocked):
    """猫の道：長方形の周りか、行って戻る直線"""
    def ok(x, y):
        return 0 <= x < W and 0 <= y < H and rows[y][x] in ".=" and (x, y) not in blocked
    for _ in range(60):
        if rng.random() < 0.5:
            x0, y0 = rng.randint(0, W - 2), rng.randint(0, H - 2)
            a, b = rng.randint(1, 3), rng.randint(1, 2)
            cells = [(x0 + i, y0) for i in range(a)] + [(x0 + a, y0 + j) for j in range(b)] + \
                    [(x0 + a - i, y0 + b) for i in range(a)] + [(x0, y0 + b - j) for j in range(b)]
        else:
            x0, y0 = rng.randint(0, W - 1), rng.randint(0, H - 1)
            dx, dy = rng.choice(list(DIRS.values()))
            n = rng.randint(3, 4)
            line = [(x0 + dx * i, y0 + dy * i) for i in range(n)]
            cells = line + line[-2:0:-1]
        if all(ok(*c) for c in cells) and len(cells) in (4, 6, 8, 12):
            return cells
    return None


KID_CYCLES = ["NNEESSWW", "EEWW", "NNSS", "EEEWWW", "SSSNNN", "NESW", "SSWWNNEE", "WWEE"]


def make_stage(rng, kids, cats, dogs, pillows):
    rows = make_layout(rng, pillows)
    if rows is None:
        return None
    blocked = set()
    free = [(x, y) for y in range(H) for x in range(W) if rows[y][x] == "." and (x, y) not in blocked]
    st_kids, st_cats, st_dogs = [], [], []
    start = next((x, y) for y, r in enumerate(rows) for x, c in enumerate(r) if c == "C")
    def far(c):
        return abs(c[0] - start[0]) + abs(c[1] - start[1]) >= 3
    for _ in range(kids):
        c = [p for p in free if p not in blocked and far(p)]
        if not c: return None
        p = rng.choice(c); blocked.add(p)
        st_kids.append((p[0], p[1], rng.choice(KID_CYCLES)))
    for _ in range(dogs):
        c = [p for p in free if p not in blocked and far(p)]
        if not c: return None
        p = rng.choice(c); blocked.add(p)
        st_dogs.append((p[0], p[1], rng.choice("NESW")))
    for _ in range(cats):
        cells = loop_cells(rng, rows, blocked | {start})
        if cells is None: return None
        st_cats.append(cells)
        blocked |= set(cells)
    if not st_dogs and "=" in "".join(rows):
        pass
    return Stage(rows, st_kids, st_cats, st_dogs)


def describe(s):
    return {"rows": s.rows, "kids": [list(k) for k in s.kids], "cats": [[list(c) for c in cat] for cat in s.cats],
            "dogs": [list(d) for d in s.dogs]}


def all_matter(s, par):
    n = len(s.kids) + len(s.cats) + len(s.dogs)
    for i in range(n):
        kids = [k for j, k in enumerate(s.kids) if j != i]
        cats = [c for j, c in enumerate(s.cats) if j != i - len(s.kids)]
        dogs = [d for j, d in enumerate(s.dogs) if j != i - len(s.kids) - len(s.cats)]
        t = Stage(s.rows, kids, cats, dogs)
        sol = t.solve()
        if sol is not None and len(sol) >= par:
            return False
    return True


def search(rng, spec, need, min_gap, max_par):
    kids, cats, dogs, pillows = spec
    out = []
    tries = 0
    while len(out) < need and tries < 20000:
        tries += 1
        s = make_stage(rng, kids, cats, dogs, pillows)
        if s is None or s.period() > 24:
            continue
        # 煙突は最初の 1 手の前から見られていないこと
        if s.start in s.seen_tiles(0, tuple(d[2] for d in s.dogs)):
            continue
        plain = s.plain_par()
        if plain >= 999:
            continue
        sol = s.solve()
        if sol is None or len(sol) > max_par:
            continue
        gap = len(sol) - plain
        if gap < min_gap:
            continue
        # どの見張りも効いていること：その見張りを外すと、最短の手数が減る
        if not all_matter(s, len(sol)):
            continue
        d = describe(s); d["par"] = len(sol); d["plain"] = plain; d["solution"] = sol
        out.append(d)
    return out


def main():
    rng = random.Random(20261214)
    plan = [
        # (数, kids, cats, dogs, pillows, 最小の差, 最大の手数)
        (3, (1, 0, 0, 1), 2, 22),
        (3, (0, 1, 0, 1), 2, 24),
        (4, (1, 1, 0, 1), 3, 26),
        (4, (1, 0, 1, 1), 3, 26),
        (6, (1, 1, 1, 1), 4, 30),
        (5, (2, 1, 0, 1), 4, 30),
        (5, (1, 1, 1, 2), 4, 36),
    ]
    stages = []
    for n, spec, gap, mx in plan:
        got = search(rng, spec, n, gap, mx)
        print(spec, len(got), [g["par"] for g in got], file=sys.stderr)
        stages += sorted(got, key=lambda g: g["par"])
    daily = []
    for spec in [(1, 1, 0, 1), (1, 0, 1, 1), (1, 1, 1, 1), (2, 1, 0, 1), (2, 0, 1, 1)]:
        got = search(rng, spec, 12, 3, 30)
        print("daily", spec, len(got), file=sys.stderr)
        daily += got
    rng.shuffle(daily)
    out = pathlib.Path(__file__).parent / "stages.json"
    out.write_text(json.dumps({"stages": stages, "daily": daily}, ensure_ascii=False))
    print(len(stages), len(daily))


if __name__ == "__main__":
    main()
