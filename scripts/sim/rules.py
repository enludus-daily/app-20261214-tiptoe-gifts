"""しのび足の配達の規則（App/Sources/Rules.swift と同じ式・同じ順番）。
ステージの解き手（幅優先）と、ステージの生成・選別に使う。"""
from collections import deque

DIRS = {"N": (0, -1), "E": (1, 0), "S": (0, 1), "W": (-1, 0)}
WALKABLE = set(".CP=K")
OPAQUE = set("#S")
RANGE = {"kid": 3, "cat": 2, "dog": 3}
HEAR = 4  # きしむ床板の音が犬に届く距離（マンハッタン）


class Stage:
    def __init__(self, rows, kids=(), cats=(), dogs=()):
        self.rows = rows
        self.h = len(rows)
        self.w = len(rows[0])
        self.kids = list(kids)  # (x, y, "NNEE")
        self.cats = [list(map(tuple, c)) for c in cats]  # [(x, y), ...] 1 ターンに 1 マス
        self.dogs = list(dogs)  # (x, y, "N")
        self.start = next((x, y) for y, r in enumerate(rows) for x, c in enumerate(r) if c == "C")
        self.pillows = [(x, y) for y, r in enumerate(rows) for x, c in enumerate(r) if c == "P"]

    def tile(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.rows[y][x]
        return "#"

    def cat_pos(self, i, t):
        loop = self.cats[i]
        return loop[t % len(loop)]

    def cat_dir(self, i, t):
        loop = self.cats[i]
        a = loop[t % len(loop)]
        b = loop[(t + 1) % len(loop)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        for k, v in DIRS.items():
            if v == (dx, dy):
                return k
        return "S"

    def kid_dir(self, i, t):
        cyc = self.kids[i][2]
        return cyc[t % len(cyc)]

    def static_blocked(self):
        return {(k[0], k[1]) for k in self.kids} | {(d[0], d[1]) for d in self.dogs}

    def clear_line(self, gx, gy, qx, qy):
        dx, dy = qx - gx, qy - gy
        steps = 8 * max(abs(dx), abs(dy))
        for k in range(1, steps):
            x2 = gx * steps + dx * k
            y2 = gy * steps + dy * k
            tx = (2 * x2 + steps) // (2 * steps)
            ty = (2 * y2 + steps) // (2 * steps)
            if (tx, ty) in ((gx, gy), (qx, qy)):
                continue
            if self.tile(tx, ty) in OPAQUE:
                return False
        return True

    def sees(self, gx, gy, f, rng, qx, qy):
        fx, fy = DIRS[f]
        rx, ry = qx - gx, qy - gy
        d = rx * fx + ry * fy
        lat = abs(rx * fy - ry * fx)
        if d < 1 or d > rng or lat > d // 2:
            return False
        return self.clear_line(gx, gy, qx, qy)

    def watchers(self, t, dog_dirs):
        """(x, y, 向き, 距離) の並び"""
        out = []
        for i, k in enumerate(self.kids):
            out.append((k[0], k[1], self.kid_dir(i, t), RANGE["kid"]))
        for i in range(len(self.cats)):
            p = self.cat_pos(i, t)
            out.append((p[0], p[1], self.cat_dir(i, t), RANGE["cat"]))
        for i, d in enumerate(self.dogs):
            out.append((d[0], d[1], dog_dirs[i], RANGE["dog"]))
        return out

    def seen_tiles(self, t, dog_dirs):
        s = set()
        for (gx, gy, f, r) in self.watchers(t, dog_dirs):
            for y in range(self.h):
                for x in range(self.w):
                    if self.sees(gx, gy, f, r, x, y):
                        s.add((x, y))
        return s

    def initial(self):
        return (self.start[0], self.start[1], 0, 0, tuple(d[2] for d in self.dogs))

    def step(self, state, action):
        """action: N/E/S/W/wait。返り値：None（動けない）か (新しい状態, 結果)。結果は ok / caught / win"""
        px, py, gifts, t, dogs = state
        nx, ny = px, py
        if action != "wait":
            dx, dy = DIRS[action]
            nx, ny = px + dx, py + dy
            if self.tile(nx, ny) not in WALKABLE:
                return None
            if (nx, ny) in self.static_blocked():
                return None
            if any(self.cat_pos(i, t) == (nx, ny) for i in range(len(self.cats))):
                return None
        tile = self.tile(nx, ny)
        if tile == "P":
            gifts |= 1 << self.pillows.index((nx, ny))
        dogs = list(dogs)
        if action != "wait" and tile == "=":
            for i, d in enumerate(self.dogs):
                ddx, ddy = nx - d[0], ny - d[1]
                if abs(ddx) + abs(ddy) <= HEAR:
                    if abs(ddx) >= abs(ddy):
                        dogs[i] = "E" if ddx > 0 else "W"
                    else:
                        dogs[i] = "S" if ddy > 0 else "N"
        dogs = tuple(dogs)
        t2 = t + 1
        caught = False
        for i in range(len(self.cats)):
            a = self.cat_pos(i, t)
            b = self.cat_pos(i, t2)
            if b == (nx, ny) or (a == (nx, ny) and b == (px, py)):
                caught = True
        if not caught and tile != "K":
            for (gx, gy, f, r) in self.watchers(t2, dogs):
                if self.sees(gx, gy, f, r, nx, ny):
                    caught = True
                    break
        ns = (nx, ny, gifts, t2, dogs)
        if caught:
            return ns, "caught"
        if gifts == (1 << len(self.pillows)) - 1 and (nx, ny) == self.start:
            return ns, "win"
        return ns, "ok"

    def period(self):
        from math import lcm
        L = 1
        for k in self.kids:
            L = lcm(L, len(k[2]))
        for c in self.cats:
            L = lcm(L, len(c))
        return L

    def solve(self, limit=200000):
        """最短の手（行動の並び）。解けなければ None"""
        L = self.period()
        s0 = self.initial()
        key = lambda s: (s[0], s[1], s[2], s[3] % L, s[4])
        prev = {key(s0): None}
        q = deque([s0])
        while q:
            s = q.popleft()
            for a in ("N", "E", "S", "W", "wait"):
                r = self.step(s, a)
                if r is None:
                    continue
                ns, res = r
                if res == "caught":
                    continue
                k = key(ns)
                if k in prev:
                    continue
                prev[k] = (key(s), a)
                if res == "win":
                    path = []
                    while prev[k] is not None:
                        k, a2 = prev[k]
                        path.append(a2)
                    return path[::-1]
                if len(prev) > limit:
                    return None
                q.append(ns)
        return None

    def plain_par(self):
        """見張りを無視した最短の手数（緊張の目安）"""
        blocked = self.static_blocked()
        targets = self.pillows
        from itertools import permutations
        def dist(a, b):
            q = deque([(a, 0)]); seen = {a}
            while q:
                (x, y), d = q.popleft()
                if (x, y) == b:
                    return d
                for dx, dy in DIRS.values():
                    n = (x + dx, y + dy)
                    if n not in seen and self.tile(*n) in WALKABLE and n not in blocked:
                        seen.add(n); q.append((n, d + 1))
            return 999
        best = 999
        for order in permutations(targets):
            pts = [self.start, *order, self.start]
            best = min(best, sum(dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1)))
        return best

    def replay(self, actions):
        s = self.initial()
        for i, a in enumerate(actions):
            r = self.step(s, a)
            if r is None:
                return "blocked", i
            s, res = r
            if res != "ok":
                return res, i + 1
        return "ok", len(actions)
