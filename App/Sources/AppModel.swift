import Foundation
import Observation
import SwiftUI

/// 起動引数（UI テスト・撮影・デモ）
struct LaunchOptions: Sendable {
    let uiTestFresh: Bool
    let screenshotScene: String?
    let demo: Bool

    static var current: LaunchOptions {
        let args = ProcessInfo.processInfo.arguments
        let scene = UserDefaults.standard.string(forKey: "screenshotScene")
        return LaunchOptions(uiTestFresh: args.contains("-uiTestFresh"),
                             screenshotScene: (scene?.isEmpty ?? true) ? nil : scene,
                             demo: args.contains("-demo"))
    }

    /// 保存されたデータを読まず・書かない
    var isEphemeral: Bool { uiTestFresh || screenshotScene != nil || demo }
    /// 動きと音を止める
    var calm: Bool { uiTestFresh || screenshotScene != nil }
    /// 撮影の名前の _ja：日本語で開く（印の無い名前はシミュレータの言語＝英語で撮られる）
    var japaneseScene: Bool { screenshotScene?.hasSuffix("_ja") ?? false }
    var sceneName: String? {
        guard let s = screenshotScene else { return nil }
        return s.hasSuffix("_ja") ? String(s.dropLast(3)) : s
    }
}

enum Route: Hashable {
    case play(Int)
}

@MainActor
@Observable
final class AppModel {
    static let progressKey = "tiptoegifts.progress.v1"
    static let settingsKey = "tiptoegifts.settings.v1"

    struct Settings: Codable, Equatable {
        var sound = true
        var haptics = true
        /// 次の見張りの光（点線）を見せる
        var showNext = true
    }

    let options: LaunchOptions
    var progress: Progress
    var settings: Settings { didSet { applySettings(); saveSettings() } }
    var path: [Route] = []
    var showOnboarding: Bool
    var showPaywall = false
    var showSettings = false
    let store: PurchaseStore
    /// 撮影で Pro の見た目を見せるときだけ true
    var previewPro = false

    var isPro: Bool { previewPro || store.entitlements.isPro }
    var scarf: Scarf { (progress.scarf.isPro && !isPro) ? .red : progress.scarf }

    static var bundleID: String { Bundle.main.bundleIdentifier ?? "com.enludus.daily.036" }
    static var proID: String { ProductID.pro(bundleID: bundleID) }

    init(options: LaunchOptions = .current) {
        self.options = options
        var loaded = Progress()
        var loadedSettings = Settings()
        if !options.isEphemeral {
            let defaults = UserDefaults.standard
            if let data = defaults.data(forKey: Self.progressKey), let p = try? JSONDecoder().decode(Progress.self, from: data) {
                loaded = p
            }
            if let data = defaults.data(forKey: Self.settingsKey), let s = try? JSONDecoder().decode(Settings.self, from: data) {
                loadedSettings = s
            }
        }
        progress = loaded
        settings = loadedSettings
        showOnboarding = !loaded.onboarded && !options.isEphemeral
        store = PurchaseStore(productIDs: [Self.proID], proProductIDs: [Self.proID])
        applySettings()
    }

    var today: Int { Catalog.dayNumber(for: Date()) }
    var dailyStage: Stage { Catalog.daily(day: today) }
    var nextHouse: Stage { Catalog.stage(progress.nextHouse(count: Catalog.houses.count)) }

    func canPlay(_ stage: Stage) -> Bool {
        if stage.isDaily { return true }
        return progress.isUnlocked(stage.id) && (!Catalog.isPro(stage) || isPro)
    }

    func open(_ stage: Stage) {
        if Catalog.isPro(stage) && !isPro {
            showPaywall = true
            return
        }
        guard canPlay(stage) else { return }
        path.append(.play(stage.id))
    }

    func finishOnboarding() {
        progress.onboarded = true
        showOnboarding = false
        save()
    }

    /// 足あと（ヒント）を使えるか：Pro か、お試しの 1 回が残っている
    var canHint: Bool { isPro || !progress.hintTrialUsed }

    func useHintTrial() {
        guard !isPro else { return }
        progress.hintTrialUsed = true
        save()
    }

    /// 1 軒を終えた（1 軒ごとに保存）。いちばん良い結果なら true
    @discardableResult
    func finish(_ model: PlayModel) -> Bool {
        let best = progress.record(stage: model.stage, moves: model.moves, stars: model.stars, closeCalls: model.closeCalls, day: today)
        save()
        return best
    }

    /// 無料の最後の家（10）を終えた日・今夜の一軒で星 3 の日に、1 度だけ Pro を見せる
    func offerProIfEarned(_ model: PlayModel) {
        guard !isPro, progress.paywallShownDay != today, !options.isEphemeral else { return }
        let earned = (model.stage.id == Catalog.freeCount && model.stars >= 1) || (model.stage.isDaily && model.stars == 3)
        guard earned else { return }
        progress.paywallShownDay = today
        save()
        showPaywall = true
    }

    func nextStage(after stage: Stage) -> Stage? {
        guard !stage.isDaily, stage.id < Catalog.houses.count else { return nil }
        return Catalog.stage(stage.id + 1)
    }

    func save() {
        guard !options.isEphemeral, let data = try? JSONEncoder().encode(progress) else { return }
        UserDefaults.standard.set(data, forKey: Self.progressKey)
    }

    private func saveSettings() {
        guard !options.isEphemeral, let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.settingsKey)
    }

    private func applySettings() {
        let feel = Feel.shared
        feel.allowed = !options.calm
        feel.soundOn = settings.sound
        feel.hapticsOn = settings.haptics
    }
}
