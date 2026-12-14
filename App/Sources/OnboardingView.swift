import SwiftUI

/// はじめの案内（3 ページ。自前のページ送り）
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    @State private var page: Int
    @State private var demo = PlayModel(stage: Catalog.stage(1))

    init(startPage: Int = 0) {
        _page = State(initialValue: startPage)
    }

    var body: some View {
        ZStack {
            Theme.nightBackground().ignoresSafeArea()
            SnowField(count: 80, seed: 5).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule().fill(i == page ? Theme.lamp : Theme.mist.opacity(0.4)).frame(width: i == page ? 28 : 10, height: 6)
                    }
                    Spacer()
                    if page < 2 {
                        Button("とばす") { app.finishOnboarding() }
                            .font(Theme.body(14, weight: .semibold)).foregroundStyle(Theme.frost)
                    }
                }
                Text(title).font(Theme.title(28)).foregroundStyle(Theme.snow).fixedSize(horizontal: false, vertical: true)
                Text(detail).font(Theme.body(16)).foregroundStyle(Theme.frost).fixedSize(horizontal: false, vertical: true)
                picture
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .animation(.easeInOut(duration: 0.25), value: page)
            .safeAreaInset(edge: .bottom) {
                LampButton(title: page < 2 ? "次へ" : "1 軒目へ", systemImage: page < 2 ? "chevron.right" : "figure.walk", id: "main.onboardNext") {
                    if page < 2 {
                        page += 1
                        if page == 1 { demo.replay(Array(demo.stage.solutionActions.prefix(4))) }
                    } else {
                        app.finishOnboarding()
                        app.open(Catalog.stage(1))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
        }
        .onAppear {
            if page >= 1 { demo.replay(Array(demo.stage.solutionActions.prefix(4))) }
        }
    }

    private var title: LocalizedStringKey {
        switch page {
        case 0: "雪の夜、煙突から"
        case 1: "1 歩うごくと、みんなも 1 歩"
        default: "家の物を使う"
        }
    }

    private var detail: LocalizedStringKey {
        switch page {
        case 0: "眠る子の枕元（靴下の所）に贈り物を置いて、煙突へもどれば配達成功。少ない手数ほど星が増えます。"
        case 1: "起きている子・猫・犬の黄色い光に入ると見つかる。点線は次の手で光る所。「待つ」で見張りだけを動かせます。見つかっても、1 手もどせば続けられます。"
        default: "きしむ床を踏むと、近くの犬が音の方を向く。こたつに入っている間は見えない。ついたては光をさえぎる。"
        }
    }

    @ViewBuilder
    private var picture: some View {
        switch page {
        case 2:
            LegendBlock()
                .frame(maxHeight: .infinity, alignment: .top)
        default:
            BoardView(model: demo, showNext: page == 1, interactive: false)
                .allowsHitTesting(false)
        }
    }
}
