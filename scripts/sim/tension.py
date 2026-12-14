"""緊張の数字：気をつけない人（9 割は見張りを無視した最短の道を進み、1 割は待つ）が見つかる割合。
python3 scripts/sim/tension.py"""
import json, random, sys, pathlib
from collections import deque
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from rules import Stage, DIRS, WALKABLE


def careless_run(s, rng):
    st = s.initial()
    blocked = s.static_blocked()
    def next_dir(frm, goal):
        q = deque([frm]); prev = {frm: None}
        while q:
            c = q.popleft()
            if c == goal: break
            for k, (dx, dy) in DIRS.items():
                n = (c[0] + dx, c[1] + dy)
                if n not in prev and s.tile(*n) in WALKABLE and n not in blocked:
                    prev[n] = (c, k); q.append(n)
        c = goal; d = None
        while prev.get(c):
            c, d = prev[c]
        return d
    for _ in range(80):
        px, py, gifts, t, dogs = st
        targets = [p for i, p in enumerate(s.pillows) if not gifts >> i & 1] or [s.start]
        goal = targets[0]
        a = "wait" if rng.random() < 0.1 else (next_dir((px, py), goal) or "wait")
        r = s.step(st, a)
        if r is None:
            r = s.step(st, "wait")
        st, res = r
        if res != "ok":
            return res
    return "timeout"


def main():
    d = json.load(open(pathlib.Path(__file__).parent / "stages.json"))
    rng = random.Random(7)
    total = caught = 0
    for i, x in enumerate(d["stages"]):
        s = Stage(x["rows"], x["kids"], x["cats"], x["dogs"])
        c = sum(careless_run(s, rng) == "caught" for _ in range(100))
        total += 100; caught += c
        print(i + 1, c)
    print("caught", caught / total)


main()
