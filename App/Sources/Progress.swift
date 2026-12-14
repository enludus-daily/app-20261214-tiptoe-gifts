import Foundation

struct HouseRecord: Codable, Equatable, Sendable {
    var stars: Int
    var moves: Int
}

/// マフラーの色（赤は無料、ほかは Pro）
enum Scarf: String, Codable, CaseIterable, Sendable {
    case red, pine, gold, sky

    var isPro: Bool { self != .red }
    var hex: UInt32 {
        switch self {
        case .red: 0xE0493C
        case .pine: 0x3FA37A
        case .gold: 0xE9B949
        case .sky: 0x6FB7F0
        }
    }
    var label: String {
        switch self {
        case .red: "赤"
        case .pine: "もみの緑"
        case .gold: "灯の金"
        case .sky: "冬空の青"
        }
    }
}

/// 端末の中だけに残す記録（UserDefaults）。1 軒を終えたときだけ保存する
struct Progress: Codable, Equatable, Sendable {
    var onboarded = false
    var best: [Int: HouseRecord] = [:]
    /// 今夜の一軒：日 → いちばん良い結果
    var dailyBest: [Int: HouseRecord] = [:]
    var paywallShownDay: Int?
    var scarf: Scarf = .red
    /// 配った贈り物の数（いままで）
    var giftsDelivered = 0
    /// ひやり（見張りの光のすぐ隣を歩いた数）
    var closeCalls = 0
    /// Pro のお試し（足あとを 1 回）
    var hintTrialUsed = false

    var totalStars: Int { best.values.reduce(0) { $0 + $1.stars } }

    func stars(_ id: Int) -> Int { best[id]?.stars ?? 0 }

    /// 前の家で星を 1 つ以上とれば開く
    func isUnlocked(_ id: Int) -> Bool { id <= 1 || stars(id - 1) >= 1 }

    /// 次に行く家（星 3 にしていない最初の、開いている家）
    func nextHouse(count: Int) -> Int {
        for id in 1...count where isUnlocked(id) && stars(id) < 3 { return id }
        return count
    }

    /// 今夜の一軒を続けた夜の数（今日か昨日まで続いていれば数える）
    func streak(today: Int) -> Int {
        var day = dailyBest[today] != nil ? today : today - 1
        var n = 0
        while dailyBest[day] != nil {
            n += 1
            day -= 1
        }
        return n
    }

    /// 1 軒の結果を入れる。いちばん良い結果を更新したら true
    @discardableResult
    mutating func record(stage: Stage, moves: Int, stars: Int, closeCalls calls: Int, day: Int) -> Bool {
        giftsDelivered += stage.pillows.count
        closeCalls += calls
        let rec = HouseRecord(stars: stars, moves: moves)
        if stage.isDaily {
            if let old = dailyBest[day], old.moves <= moves { return false }
            dailyBest[day] = rec
            return true
        }
        if let old = best[stage.id], old.stars > stars || (old.stars == stars && old.moves <= moves) { return false }
        best[stage.id] = rec
        return true
    }
}
