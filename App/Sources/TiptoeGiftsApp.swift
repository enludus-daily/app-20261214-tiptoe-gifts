import SwiftUI

@main
struct TiptoeGiftsApp: App {
    @State private var app = AppModel()

    init() {
        // UI テスト（-uiTestFresh）では画面の切り替えの動きを止める（遅いシミュレータで「押せない」と誤って落ちないように）
        if ProcessInfo.processInfo.arguments.contains("-uiTestFresh") {
            UIView.setAnimationsEnabled(false)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(\.locale, app.options.japaneseScene ? Locale(identifier: "ja_JP") : Locale.current)
                .preferredColorScheme(.dark)
                .tint(Theme.lamp)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        Group {
            if app.options.demo {
                DemoPlayer()
            } else if let scene = app.options.sceneName {
                ScreenshotScene(name: scene)
            } else {
                NavigationStack(path: $app.path) {
                    HomeView()
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: Route.self) { route in
                            switch route {
                            case .play(let id): PlayScreen(stageID: id).id(id)
                            }
                        }
                }
                .fullScreenCover(isPresented: $app.showOnboarding) {
                    OnboardingView()
                }
            }
        }
        .transaction { t in
            if app.options.calm { t.disablesAnimations = true }
        }
        .sheet(isPresented: $app.showPaywall) { PaywallView() }
        .sheet(isPresented: $app.showSettings) { SettingsView() }
        .task { await app.store.load() }
    }
}

/// 撮影とデモで使う家
enum ShotStage {
    /// 子ども・猫・犬がそろう家
    static let play = 15
    /// デモ（無料の家）
    static let demo = 9
}

/// -demo：無料の 9 軒目を人の操作なしで配る（YouTube の録画用。保存はしない）
struct DemoPlayer: View {
    @State private var model = PlayModel(stage: Catalog.stage(ShotStage.demo))

    var body: some View {
        NavigationStack { PlayView(model: model) }
            .task {
                try? await Task.sleep(for: .seconds(1.5))
                for a in model.stage.solutionActions {
                    model.act(a)
                    try? await Task.sleep(for: .milliseconds(560))
                }
            }
    }
}

/// -screenshotScene <名前> で開く画面（CI の撮影）。名前の後ろの _ja は日本語で開く
struct ScreenshotScene: View {
    @Environment(AppModel.self) private var app
    let name: String
    @State private var model: PlayModel?
    @State private var ready = false

    var body: some View {
        Group {
            if ready { content } else { Theme.nightBackground().ignoresSafeArea() }
        }
        .task { prepare() }
    }

    @ViewBuilder
    private var content: some View {
        switch name {
        case "onboarding": OnboardingView(startPage: 0)
        case "onboarding2": OnboardingView(startPage: 1)
        case "onboarding3": OnboardingView(startPage: 2)
        case "paywall": PaywallView()
        case "settings": SettingsView()
        case "demo": DemoPlayer()
        case "play", "caught", "result", "first", "hint":
            if let model { NavigationStack { PlayView(model: model) } }
        case "wide":
            if let model { WideFrame { NavigationStack { PlayView(model: model) } } }
        case "widehome":
            WideFrame { NavigationStack { HomeView().toolbar(.hidden, for: .navigationBar) } }
        default:
            NavigationStack { HomeView().toolbar(.hidden, for: .navigationBar) }
        }
    }

    private func prepare() {
        app.progress = name == "empty" || name == "first" ? Progress(onboarded: true) : SampleProgress.make(today: app.today)
        let stage = Catalog.stage(ShotStage.play)
        let sol = stage.solutionActions
        switch name {
        case "first":
            model = PlayModel(stage: Catalog.stage(1))
        case "play", "wide", "hint":
            let m = PlayModel(stage: stage)
            m.replay(Array(sol.prefix(sol.count / 2)))
            if name == "hint" { m.showHint() }
            model = m
        case "caught":
            model = Self.caughtModel(stage)
        case "result":
            let m = PlayModel(stage: stage)
            m.replay(sol)
            model = m
        default:
            break
        }
        ready = true
    }

    /// 最短の道を途中まで進み、見つかる 1 手を選んだ場面
    @MainActor static func caughtModel(_ stage: Stage) -> PlayModel {
        let sol = stage.solutionActions
        for k in stride(from: sol.count / 2, to: sol.count, by: 1) {
            let probe = PlayModel(stage: stage)
            probe.replay(Array(sol.prefix(k)))
            for a in Action.all {
                guard let r = stage.step(probe.state, a), case .caught = r.1 else { continue }
                probe.replay([a])
                return probe
            }
        }
        return PlayModel(stage: stage)
    }
}

/// 撮影用の見本の記録
enum SampleProgress {
    static func make(today: Int) -> Progress {
        var p = Progress(onboarded: true)
        let stars = [3, 3, 2, 3, 3, 2, 3, 1, 3, 2, 3, 2, 3]
        for (i, s) in stars.enumerated() {
            let par = Catalog.stage(i + 1).par
            p.best[i + 1] = HouseRecord(stars: s, moves: par + (3 - s) * 2)
        }
        for back in [0, 1, 2, 4, 5] {
            p.dailyBest[today - back] = HouseRecord(stars: back == 0 ? 3 : 2, moves: 22 + back)
        }
        p.giftsDelivered = 21
        p.closeCalls = 37
        return p
    }
}

/// 広い画面（iPhone Duo の内側）の並びを、普通の画面に縮めて撮る
struct WideFrame<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            let size = CGSize(width: 900, height: 640)
            let scale = proxy.size.width / size.width
            content()
                .environment(\.horizontalSizeClass, .regular)
                .frame(width: size.width, height: size.height)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: proxy.size.width, height: size.height * scale, alignment: .topLeading)
                .frame(maxHeight: .infinity, alignment: .center)
        }
        .background(Theme.nightBackground().ignoresSafeArea())
    }
}
