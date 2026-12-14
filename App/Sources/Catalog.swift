import Foundation

/// 30 軒と今夜の一軒の並び
enum Catalog {
    /// 無料で遊べる軒数（11 軒目からは Pro）
    static let freeCount = 10
    static var houses: [Stage] { StageData.houses }

    /// 家の名前（日本語がキー。英語は Localizable.xcstrings）
    static let names: [String] = [
        "もみの木の家", "赤い戸の家", "坂の上の家", "パン屋の二階", "時計屋の家",
        "灯台守の家", "雪だるまの家", "青い屋根の家", "井戸のある家", "風見どりの家",
        "本屋の奥", "星見の家", "ろうそく屋の家", "橋のたもとの家", "森のはずれの家",
        "楽器屋の家", "りんご畑の家", "煙突の高い家", "郵便局の上", "粉ひき小屋",
        "庭師の家", "鐘つきの家", "毛糸屋の家", "丘のふもとの家", "駅前の家",
        "ふたごの家", "湖のほとりの家", "大きな窓の家", "石だたみの家", "町長の家",
    ]

    static func name(_ stage: Stage) -> String {
        stage.isDaily ? "今夜の一軒" : names[(stage.id - 1) % names.count]
    }

    static func stage(_ id: Int) -> Stage {
        if id >= 1000 { return StageData.daily[(id - 1000) % StageData.daily.count] }
        return houses[max(0, min(houses.count - 1, id - 1))]
    }

    static func isPro(_ stage: Stage) -> Bool { !stage.isDaily && stage.id > freeCount }

    /// 2026-12-14 を 0 とした日の番号（端末の暦で日が変わる）
    static func dayNumber(for date: Date, calendar: Calendar = .current) -> Int {
        var c = DateComponents()
        c.year = 2026; c.month = 12; c.day = 14
        let origin = calendar.date(from: c) ?? date
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: origin), to: calendar.startOfDay(for: date)).day ?? 0
    }

    static func daily(day: Int) -> Stage {
        let n = StageData.daily.count
        return StageData.daily[((day % n) + n) % n]
    }
}
