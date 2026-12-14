import Foundation

// しのび足の配達の規則。scripts/sim/rules.py と同じ式・同じ順番にする（テストで 90 軒の最短の手数を突き合わせる）。

enum Dir: Character, CaseIterable, Sendable, Codable {
    case n = "N", e = "E", s = "S", w = "W"

    var dx: Int { switch self { case .e: 1; case .w: -1; default: 0 } }
    var dy: Int { switch self { case .s: 1; case .n: -1; default: 0 } }
    /// 画面の上が 0、時計回りのラジアン
    var angle: Double { switch self { case .n: -.pi / 2; case .e: 0; case .s: .pi / 2; case .w: .pi } }
}

enum Action: Hashable, Sendable {
    case move(Dir)
    case wait

    static let all: [Action] = [.move(.n), .move(.e), .move(.s), .move(.w), .wait]

    var code: Character {
        switch self {
        case .move(let d): d.rawValue
        case .wait: "."
        }
    }

    init?(code: Character) {
        if code == "." { self = .wait } else if let d = Dir(rawValue: code) { self = .move(d) } else { return nil }
    }
}

struct Pt: Hashable, Sendable, Codable {
    var x: Int
    var y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    func moved(_ d: Dir) -> Pt { Pt(x + d.dx, y + d.dy) }
}

/// 家のマス
enum Tile: Character, Sendable {
    case wall = "#", floor = ".", chimney = "C", pillow = "P", bed = "B", screen = "S", table = "T", creak = "=", kotatsu = "K"

    var walkable: Bool { [.floor, .chimney, .pillow, .creak, .kotatsu].contains(self) }
    /// 視線をさえぎる
    var opaque: Bool { self == .wall || self == .screen }
}

enum WatcherKind: Sendable {
    case kid, cat, dog

    /// 見える距離（マス）
    var range: Int { switch self { case .kid: 3; case .cat: 2; case .dog: 3 } }
}

struct Watcher: Equatable, Sendable {
    let kind: WatcherKind
    let at: Pt
    let facing: Dir
}

struct Kid: Sendable {
    let at: Pt
    /// 1 ターンごとの向き（くり返す）
    let cycle: [Dir]

    init(_ at: Pt, _ cycle: String) {
        self.at = at
        self.cycle = cycle.compactMap { Dir(rawValue: $0) }
    }
}

struct Dog: Sendable {
    let at: Pt
    let facing: Dir

    init(_ at: Pt, _ facing: Dir) {
        self.at = at
        self.facing = facing
    }
}

/// きしむ床板の音が犬に届く距離（マンハッタン）
let hearingDistance = 4

struct GameState: Hashable, Sendable {
    var pos: Pt
    /// 置いた贈り物（枕元ごとのビット）
    var gifts: Int
    /// 経ったターン＝使った手数
    var t: Int
    var dogs: [Dir]
}

enum StepResult: Equatable, Sendable {
    case ok
    /// 見つかった（見つけた見張りの番号。猫にぶつかったときも）
    case caught(Int)
    case win
}

struct Stage: Sendable, Identifiable {
    let id: Int
    let rows: [[Tile]]
    let kids: [Kid]
    let cats: [[Pt]]
    let dogs: [Dog]
    /// 最短の手数（scripts/sim の幅優先で求めた値。テストで Swift の解き手と突き合わせる）
    let par: Int
    /// 最短の手の一つ（N/E/S/W と . ＝待つ）
    let solution: String
    let isDaily: Bool

    let width: Int
    let height: Int
    let start: Pt
    let pillows: [Pt]

    init(id: Int, rows: [String], kids: [Kid], cats: [[Pt]], dogs: [Dog], par: Int, solution: String, isDaily: Bool = false) {
        self.id = id
        self.rows = rows.map { $0.map { Tile(rawValue: $0) ?? .floor } }
        self.kids = kids
        self.cats = cats
        self.dogs = dogs
        self.par = par
        self.solution = solution
        self.isDaily = isDaily
        height = rows.count
        width = rows.first?.count ?? 0
        var s = Pt(0, 0)
        var p: [Pt] = []
        for (y, r) in self.rows.enumerated() {
            for (x, c) in r.enumerated() {
                if c == .chimney { s = Pt(x, y) }
                if c == .pillow { p.append(Pt(x, y)) }
            }
        }
        start = s
        pillows = p
    }

    var allGifts: Int { (1 << pillows.count) - 1 }
    var watcherCount: Int { kids.count + cats.count + dogs.count }
    var solutionActions: [Action] { solution.compactMap(Action.init(code:)) }

    func tile(_ p: Pt) -> Tile {
        guard p.x >= 0, p.y >= 0, p.x < width, p.y < height else { return .wall }
        return rows[p.y][p.x]
    }

    func catPos(_ i: Int, _ t: Int) -> Pt {
        let loop = cats[i]
        return loop[t % loop.count]
    }

    func catDir(_ i: Int, _ t: Int) -> Dir {
        let loop = cats[i]
        let a = loop[t % loop.count]
        let b = loop[(t + 1) % loop.count]
        return Dir.allCases.first { $0.dx == b.x - a.x && $0.dy == b.y - a.y } ?? .s
    }

    func kidDir(_ i: Int, _ t: Int) -> Dir {
        let c = kids[i].cycle
        return c[t % c.count]
    }

    var staticBlocked: Set<Pt> { Set(kids.map(\.at) + dogs.map(\.at)) }

    var initial: GameState { GameState(pos: start, gifts: 0, t: 0, dogs: dogs.map(\.facing)) }

    /// 見張りの並び：子ども → 猫 → 犬（番号は StepResult.caught の番号）
    func watchers(t: Int, dogs dogDirs: [Dir]) -> [Watcher] {
        var out: [Watcher] = []
        for (i, k) in kids.enumerated() { out.append(Watcher(kind: .kid, at: k.at, facing: kidDir(i, t))) }
        for i in cats.indices { out.append(Watcher(kind: .cat, at: catPos(i, t), facing: catDir(i, t))) }
        for (i, d) in dogs.enumerated() { out.append(Watcher(kind: .dog, at: d.at, facing: dogDirs[i])) }
        return out
    }

    func clearLine(_ g: Pt, _ q: Pt) -> Bool {
        let dx = q.x - g.x, dy = q.y - g.y
        let steps = 8 * max(abs(dx), abs(dy))
        guard steps > 1 else { return true }
        for k in 1..<steps {
            let x2 = g.x * steps + dx * k
            let y2 = g.y * steps + dy * k
            let t = Pt((2 * x2 + steps) / (2 * steps), (2 * y2 + steps) / (2 * steps))
            if t == g || t == q { continue }
            if tile(t).opaque { return false }
        }
        return true
    }

    func sees(_ w: Watcher, _ q: Pt) -> Bool {
        let rx = q.x - w.at.x, ry = q.y - w.at.y
        let d = rx * w.facing.dx + ry * w.facing.dy
        let lat = abs(rx * w.facing.dy - ry * w.facing.dx)
        if d < 1 || d > w.kind.range || lat > d / 2 { return false }
        return clearLine(w.at, q)
    }

    /// 見張りごとの、見えているマス（画面の扇形）
    func cones(t: Int, dogs: [Dir]) -> [[Pt]] {
        watchers(t: t, dogs: dogs).map { w in
            var cells: [Pt] = []
            for y in 0..<height {
                for x in 0..<width where sees(w, Pt(x, y)) { cells.append(Pt(x, y)) }
            }
            return cells
        }
    }

    /// 1 手進める。動けないときは nil（手数は増えない）
    func step(_ s: GameState, _ action: Action) -> (GameState, StepResult)? {
        var next = s.pos
        if case .move(let d) = action {
            next = s.pos.moved(d)
            if !tile(next).walkable { return nil }
            if staticBlocked.contains(next) { return nil }
            if cats.indices.contains(where: { catPos($0, s.t) == next }) { return nil }
        }
        let here = tile(next)
        var gifts = s.gifts
        if here == .pillow, let i = pillows.firstIndex(of: next) { gifts |= 1 << i }
        var dogDirs = s.dogs
        if action != .wait, here == .creak {
            for (i, d) in dogs.enumerated() {
                let ddx = next.x - d.at.x, ddy = next.y - d.at.y
                if abs(ddx) + abs(ddy) <= hearingDistance {
                    if abs(ddx) >= abs(ddy) { dogDirs[i] = ddx > 0 ? .e : .w } else { dogDirs[i] = ddy > 0 ? .s : .n }
                }
            }
        }
        let t2 = s.t + 1
        let ns = GameState(pos: next, gifts: gifts, t: t2, dogs: dogDirs)
        for i in cats.indices {
            let a = catPos(i, s.t), b = catPos(i, t2)
            if b == next || (a == next && b == s.pos) { return (ns, .caught(kids.count + i)) }
        }
        if here != .kotatsu {
            for (i, w) in watchers(t: t2, dogs: dogDirs).enumerated() where sees(w, next) {
                return (ns, .caught(i))
            }
        }
        if gifts == allGifts && next == start { return (ns, .win) }
        return (ns, .ok)
    }

    var period: Int {
        var l = 1
        for k in kids { l = lcm(l, k.cycle.count) }
        for c in cats { l = lcm(l, c.count) }
        return l
    }

    private struct Key: Hashable {
        let pos: Pt
        let gifts: Int
        let phase: Int
        let dogs: [Dir]
    }

    /// その状態からの最短の手（幅優先）。届かなければ nil
    func solve(from s0: GameState? = nil, limit: Int = 200_000) -> [Action]? {
        let s0 = s0 ?? initial
        let l = period
        func key(_ s: GameState) -> Key { Key(pos: s.pos, gifts: s.gifts, phase: s.t % l, dogs: s.dogs) }
        let k0 = key(s0)
        var prev: [Key: (Key, Action)] = [:]
        var seen: Set<Key> = [k0]
        var queue: [GameState] = [s0]
        var head = 0
        while head < queue.count {
            let s = queue[head]
            head += 1
            for a in Action.all {
                guard let r = step(s, a) else { continue }
                let (ns, res) = r
                if case .caught = res { continue }
                let k = key(ns)
                if seen.contains(k) { continue }
                seen.insert(k)
                prev[k] = (key(s), a)
                if res == .win {
                    var path: [Action] = []
                    var c = k
                    while c != k0, let link = prev[c] {
                        path.append(link.1)
                        c = link.0
                    }
                    return path.reversed()
                }
                if seen.count > limit { return nil }
                queue.append(ns)
            }
        }
        return nil
    }

    /// 1 軒の星：最短の手数なら 3、+2 手までなら 2、それより多ければ 1
    func stars(moves: Int) -> Int {
        if moves <= par { return 3 }
        if moves <= par + 2 { return 2 }
        return 1
    }
}

func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
func lcm(_ a: Int, _ b: Int) -> Int { a / gcd(a, b) * b }
