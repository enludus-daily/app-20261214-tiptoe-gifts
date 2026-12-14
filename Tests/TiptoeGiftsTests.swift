import Foundation
import Testing
@testable import TiptoeGifts

struct StageTests {
    static let all: [Stage] = StageData.houses + StageData.daily

    @Test func thereAreThirtyHousesAndSixtyNights() {
        #expect(StageData.houses.count == 30)
        #expect(StageData.daily.count == 60)
        #expect(Catalog.names.count == 30)
    }

    /// 90 軒とも、Swift の解き手の最短の手数が Python（scripts/sim）と同じ
    @Test(arguments: StageTests.all.map(\.id))
    func swiftSolverMatchesPar(id: Int) throws {
        let stage = Catalog.stage(id)
        let path = try #require(stage.solve(), "\(id) が解けない")
        #expect(path.count == stage.par, "\(id): Swift \(path.count) 手 / Python \(stage.par) 手")
    }

    /// 書いてある最短の手で、見つからずに配り終える
    @Test(arguments: StageTests.all.map(\.id))
    @MainActor
    func storedSolutionWins(id: Int) {
        let stage = Catalog.stage(id)
        let m = PlayModel(stage: stage)
        m.replay(stage.solutionActions)
        #expect(m.phase == .won)
        #expect(m.moves == stage.par)
        #expect(m.stars == 3)
    }

    @Test func everyHouseHasChimneyAndPillow() {
        for s in Self.all {
            #expect(s.tile(s.start) == .chimney)
            #expect(!s.pillows.isEmpty)
            #expect(s.watcherCount >= 1)
        }
    }

    @Test func starsFollowTheMoves() {
        let s = Catalog.stage(1)
        #expect(s.stars(moves: s.par) == 3)
        #expect(s.stars(moves: s.par + 2) == 2)
        #expect(s.stars(moves: s.par + 3) == 1)
    }

    /// 同じ手なら同じ結果（決まっている）
    @Test func sameMovesSameResult() {
        let s = Catalog.stage(15)
        var a = s.initial, b = s.initial
        for act in s.solutionActions.prefix(10) {
            a = s.step(a, act)!.0
            b = s.step(b, act)!.0
        }
        #expect(a == b)
    }
}

struct RuleTests {
    /// 右を向いた子：前 3 マスまで見える。壁の向こうは見えない
    @Test func coneIsBlockedByWalls() {
        let s = Stage(id: 900, rows: [".......", "...#...", "......."], kids: [Kid(Pt(1, 1), "E")], cats: [], dogs: [],
                      par: 0, solution: "")
        let w = s.watchers(t: 0, dogs: [])[0]
        #expect(s.sees(w, Pt(2, 1)))
        #expect(!s.sees(w, Pt(4, 1)))
        #expect(s.sees(w, Pt(3, 0)))
        #expect(!s.sees(w, Pt(0, 1)))
        #expect(!s.sees(w, Pt(2, 0)))
    }

    @Test func creakTurnsNearbyDog() {
        let s = Stage(id: 901, rows: ["C=.....", ".......", "P......"], kids: [], cats: [], dogs: [Dog(Pt(3, 2), .e)],
                      par: 0, solution: "")
        let r = s.step(s.initial, .move(.e))!
        #expect(r.0.dogs == [.w])
        #expect(r.1 == .ok)
    }

    @Test func kotatsuHides() {
        let s = Stage(id: 902, rows: ["CK.....", ".......", "P......"], kids: [Kid(Pt(3, 0), "W")], cats: [], dogs: [],
                      par: 0, solution: "")
        let r = s.step(s.initial, .move(.e))!
        #expect(r.1 == .ok)
        let r2 = s.step(r.0, .move(.e))!
        #expect(r2.1 == .caught(0))
    }

    @Test func walkingIntoTheCatIsCaught() {
        let s = Stage(id: 903, rows: ["C......", ".......", "P......"], kids: [], cats: [[Pt(3, 0), Pt(2, 0), Pt(1, 0), Pt(2, 0)]], dogs: [],
                      par: 0, solution: "")
        // 猫が (2,0) に来て左を向くので、待っていると見つかる
        let r = s.step(s.initial, .wait)!
        #expect(r.1 == .caught(0))
    }

    @Test func wallsAndGuardsBlockMoves() {
        let s = Stage(id: 904, rows: ["C#.....", ".......", "P......"], kids: [Kid(Pt(0, 1), "S")], cats: [], dogs: [],
                      par: 0, solution: "")
        #expect(s.step(s.initial, .move(.e)) == nil)
        #expect(s.step(s.initial, .move(.s)) == nil)
        #expect(s.step(s.initial, .move(.n)) == nil)
    }
}

@MainActor
struct PlayModelTests {
    /// 見つかっても、1 手もどせば同じ所から続けられる（減点はない）
    @Test func caughtThenUndoContinues() {
        let stage = Catalog.stage(ShotStage.play)
        let m = ScreenshotScene.caughtModel(stage)
        guard case .caught = m.phase else {
            Issue.record("見つかる場面が作れない")
            return
        }
        let moves = m.moves
        m.undo()
        #expect(m.phase == .playing)
        #expect(m.moves == moves - 1)
    }

    @Test func undoAndRestart() {
        let m = PlayModel(stage: Catalog.stage(1))
        m.replay(Array(m.stage.solutionActions.prefix(3)))
        #expect(m.moves == 3)
        m.undo()
        #expect(m.moves == 2)
        m.restart()
        #expect(m.moves == 0)
        #expect(!m.canUndo)
    }

    @Test func bumpDoesNotSpendAMove() {
        let m = PlayModel(stage: Catalog.stage(1))
        var blocked: Action?
        for a in Action.all where m.stage.step(m.state, a) == nil { blocked = a }
        if let blocked {
            #expect(!m.act(blocked))
            #expect(m.moves == 0)
        }
    }

    /// 足あと：ここからの最短の手の、はじめの 3 手
    @Test func hintShowsTheNextThreeSteps() {
        let stage = Catalog.stage(15)
        let m = PlayModel(stage: stage)
        m.replay(Array(stage.solutionActions.prefix(5)))
        m.showHint()
        #expect(m.hint.count == 3)
        for a in m.hint { m.act(a) }
        #expect(m.phase == .playing)
        #expect(m.stage.solve(from: m.state)?.count == stage.par - 8)
    }

    @Test func giftIsPlacedOnThePillow() {
        let stage = Catalog.stage(1)
        let m = PlayModel(stage: stage)
        for a in stage.solutionActions {
            m.act(a)
            if m.allPlaced { break }
        }
        #expect(m.giftsPlaced == 1)
        #expect(m.phase == .playing)
    }
}

/// 緊張の数字：1 手先だけを見る人（8 割は近づく安全な手、2 割は安全な手からでたらめ）が見つかる割合が 2〜4 割前後
struct TensionTests {
    struct LCG {
        var s: UInt64
        mutating func next() -> Double {
            s = s &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(s >> 11) / Double(1 << 53)
        }
    }

    static func distances(_ stage: Stage, to goal: Pt) -> [Pt: Int] {
        var d: [Pt: Int] = [goal: 0]
        var q = [goal]
        var h = 0
        let blocked = stage.staticBlocked
        while h < q.count {
            let c = q[h]; h += 1
            for dir in Dir.allCases {
                let n = c.moved(dir)
                if d[n] == nil, stage.tile(n).walkable, !blocked.contains(n) {
                    d[n] = d[c]! + 1
                    q.append(n)
                }
            }
        }
        return d
    }

    static func carefulRun(_ stage: Stage, _ rng: inout LCG) -> String {
        var st = stage.initial
        for _ in 0..<80 {
            let target = stage.pillows.indices.first { st.gifts >> $0 & 1 == 0 }.map { stage.pillows[$0] } ?? stage.start
            let dm = distances(stage, to: target)
            var safe: [(Int, Double, GameState)] = []
            for a in Action.all {
                guard let r = stage.step(st, a) else { continue }
                if r.1 == .win { return "win" }
                if case .caught = r.1 { continue }
                safe.append((dm[r.0.pos] ?? 99, rng.next(), r.0))
            }
            if safe.isEmpty { return "caught" }
            safe.sort { ($0.0, $0.1) < ($1.0, $1.1) }
            st = rng.next() < 0.8 ? safe[0].2 : safe[Int(rng.next() * Double(safe.count)) % safe.count].2
        }
        return "timeout"
    }

    @Test func oneStepLookaheadIsNotEnough() {
        var rng = LCG(s: 3)
        var caught = 0, total = 0
        for stage in StageData.houses {
            for _ in 0..<40 {
                if Self.carefulRun(stage, &rng) == "caught" { caught += 1 }
                total += 1
            }
        }
        let rate = Double(caught) / Double(total)
        #expect(rate >= 0.15 && rate <= 0.45, "見つかる割合 \(rate)")
    }

    /// はじめの家は、1 手先だけを見ても配れる（最初の 1 回がつらくない）
    @Test func firstHouseIsGentle() {
        var rng = LCG(s: 9)
        let wins = (0..<40).filter { _ in Self.carefulRun(Catalog.stage(1), &rng) == "win" }.count
        #expect(wins >= 30)
    }
}

struct ProgressTests {
    @Test func unlockAndNext() {
        var p = Progress()
        #expect(p.isUnlocked(1))
        #expect(!p.isUnlocked(2))
        p.record(stage: Catalog.stage(1), moves: 30, stars: 1, closeCalls: 2, day: 0)
        #expect(p.isUnlocked(2))
        #expect(p.nextHouse(count: 30) == 1)
        #expect(p.giftsDelivered == 1)
        #expect(p.closeCalls == 2)
    }

    @Test func keepsTheBest() {
        var p = Progress()
        let s = Catalog.stage(1)
        let first = p.record(stage: s, moves: s.par + 1, stars: 2, closeCalls: 0, day: 0)
        let worse = p.record(stage: s, moves: s.par + 5, stars: 1, closeCalls: 0, day: 0)
        let better = p.record(stage: s, moves: s.par, stars: 3, closeCalls: 0, day: 0)
        #expect(first)
        #expect(!worse)
        #expect(better)
        #expect(p.best[1]?.stars == 3)
    }

    @Test func streakCountsNights() {
        var p = Progress()
        let d = Catalog.daily(day: 5)
        for day in [3, 4, 5] { p.record(stage: d, moves: 20, stars: 3, closeCalls: 0, day: day) }
        #expect(p.streak(today: 5) == 3)
        #expect(p.streak(today: 6) == 3)
        #expect(p.streak(today: 7) == 0)
    }

    @Test func dailyWrapsAndDayNumber() {
        #expect(Catalog.daily(day: -1).id == Catalog.daily(day: 59).id)
        var c = DateComponents()
        c.year = 2026; c.month = 12; c.day = 16; c.hour = 23
        let date = Calendar.current.date(from: c)!
        #expect(Catalog.dayNumber(for: date) == 2)
    }

    @Test func proHousesStartAtEleven() {
        #expect(!Catalog.isPro(Catalog.stage(10)))
        #expect(Catalog.isPro(Catalog.stage(11)))
        #expect(!Catalog.isPro(Catalog.daily(day: 0)))
    }
}
