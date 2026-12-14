import SwiftUI

/// 雪の夜の町。配った家の窓に灯がともる
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            Theme.nightBackground().ignoresSafeArea()
            SnowField(count: 90, seed: 11).ignoresSafeArea()
            if sizeClass == .regular { wide } else { compact }
        }
    }

    private var compact: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                TonightCard()
                StatsRow()
                TownSection(columns: 5)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            bottomBar.padding(.horizontal, 16).padding(.bottom, 6).padding(.top, 8)
                .background(LinearGradient(colors: [Theme.dusk.opacity(0), Theme.dusk], startPoint: .top, endPoint: .center).ignoresSafeArea())
        }
    }

    private var wide: some View {
        HStack(alignment: .top, spacing: 28) {
            VStack(alignment: .leading, spacing: 18) {
                header
                TonightCard()
                StatsRow()
                Spacer(minLength: 0)
                bottomBar
            }
            .frame(width: 360)
            ScrollView {
                TownSection(columns: 6).padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("しのび足の配達").font(Theme.title(30)).foregroundStyle(Theme.snow)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text("雪の夜、眠る子の枕元へ。見張りの光をよけて。").font(Theme.body(14)).foregroundStyle(Theme.frost)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button { app.showSettings = true } label: {
                Image(systemName: "gearshape.fill").font(.system(size: 18, weight: .bold)).foregroundStyle(Theme.snow)
                    .frame(width: 42, height: 42).background(Circle().fill(Theme.dusk))
            }
            .accessibilityLabel(Text("設定"))
            .accessibilityIdentifier("home.settings")
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            FrostButton(title: "今夜の一軒", systemImage: "moon.stars.fill", id: "main.daily") { app.open(app.dailyStage) }
            LampButton(title: nextTitle, systemImage: "figure.walk", id: "main.play") { app.open(app.nextHouse) }
        }
    }

    private var nextTitle: LocalizedStringKey {
        let id = app.nextHouse.id
        return app.progress.best.isEmpty ? "1 軒目へ" : "\(id) 軒目へ"
    }
}

/// 今夜の一軒（毎日かわる家）と、続けた夜
struct TonightCard: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let rec = app.progress.dailyBest[app.today]
        let streak = app.progress.streak(today: app.today)
        HStack(spacing: 14) {
            HousePreview(stage: app.dailyStage)
                .frame(width: 104, height: 132)
            VStack(alignment: .leading, spacing: 6) {
                Text("今夜の一軒").font(Theme.title(20)).foregroundStyle(Theme.snow)
                if let rec {
                    StarsRow(stars: rec.stars, size: 16)
                    Text("\(rec.moves) 手で配った。もっと短くできる？").font(Theme.body(13)).foregroundStyle(Theme.frost)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("毎晩かわる 1 軒。今夜はまだ配っていない。").font(Theme.body(13)).foregroundStyle(Theme.frost)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill").foregroundStyle(Theme.ember)
                    Text("続けた夜 \(streak)").font(Theme.number(15)).foregroundStyle(Theme.lamp)
                }
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(PanelBackground())
        .contentShape(Rectangle())
        .onTapGesture { app.open(app.dailyStage) }
    }
}

/// 小さな家の見取り図（押せない）
struct HousePreview: View {
    @State private var model: PlayModel

    init(stage: Stage) {
        _model = State(initialValue: PlayModel(stage: stage))
    }

    var body: some View {
        BoardView(model: model, showNext: false, interactive: false)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct StatsRow: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        HStack(spacing: 8) {
            stat("配った贈り物", "\(app.progress.giftsDelivered)", "gift.fill")
            stat("星", "\(app.progress.totalStars)/90", "star.fill")
            stat("ひやり", "\(app.progress.closeCalls)", "wind")
        }
    }

    private func stat(_ title: LocalizedStringKey, _ value: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.lamp)
                Text(title).font(Theme.body(12, weight: .semibold)).foregroundStyle(Theme.frost).lineLimit(1).minimumScaleFactor(0.7)
            }
            Text(value).font(Theme.number(22)).foregroundStyle(Theme.snow)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.dusk.opacity(0.9)))
    }
}

/// 30 軒の町
struct TownSection: View {
    @Environment(AppModel.self) private var app
    let columns: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("雪の町").font(Theme.title(20)).foregroundStyle(Theme.snow)
                Spacer()
                Text("灯った家 \(app.progress.best.count)/30").font(Theme.number(14)).foregroundStyle(Theme.lamp)
            }
            if app.progress.best.isEmpty {
                Text("1 軒目から。配った家の窓に灯がともります。星 1 つで次の家が開きます。")
                    .font(Theme.body(13)).foregroundStyle(Theme.frost)
                    .fixedSize(horizontal: false, vertical: true)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 10) {
                ForEach(Catalog.houses) { stage in
                    HouseTile(stage: stage,
                              record: app.progress.best[stage.id],
                              unlocked: app.progress.isUnlocked(stage.id),
                              pro: Catalog.isPro(stage) && !app.isPro)
                        .onTapGesture { app.open(stage) }
                        .accessibilityIdentifier("house.\(stage.id)")
                }
            }
        }
    }
}

/// 町の 1 軒（正面から見た家。配ったら窓が灯る）
struct HouseTile: View {
    let stage: Stage
    let record: HouseRecord?
    let unlocked: Bool
    let pro: Bool

    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                Canvas { ctx, size in
                    let w = size.width, h = size.height
                    let lit = record != nil
                    // 屋根（雪）
                    var roof = Path()
                    roof.move(to: CGPoint(x: w * 0.06, y: h * 0.46))
                    roof.addLine(to: CGPoint(x: w * 0.5, y: h * 0.1))
                    roof.addLine(to: CGPoint(x: w * 0.94, y: h * 0.46))
                    roof.closeSubpath()
                    // 煙突
                    let chim = CGRect(x: w * 0.66, y: h * 0.12, width: w * 0.12, height: h * 0.22)
                    ctx.fill(Path(chim), with: .color(Color(hex: 0x6A3B33)))
                    if (record?.stars ?? 0) == 3 {
                        for k in 0..<3 {
                            let d = w * (0.07 + 0.03 * CGFloat(k))
                            ctx.fill(Path(ellipseIn: CGRect(x: chim.midX - d / 2 + CGFloat(k) * w * 0.04, y: chim.minY - h * (0.08 + 0.08 * CGFloat(k)), width: d, height: d)),
                                     with: .color(Theme.frost.opacity(0.6 - 0.15 * Double(k))))
                        }
                    }
                    ctx.fill(roof, with: .color(Theme.snow))
                    let front = CGRect(x: w * 0.14, y: h * 0.44, width: w * 0.72, height: h * 0.5)
                    ctx.fill(Path(front), with: .color(unlocked ? Theme.plank : Theme.dusk))
                    let win = CGRect(x: w * 0.24, y: h * 0.54, width: w * 0.2, height: h * 0.16)
                    let win2 = CGRect(x: w * 0.56, y: h * 0.54, width: w * 0.2, height: h * 0.16)
                    for r in [win, win2] {
                        if lit {
                            ctx.fill(Path(ellipseIn: r.insetBy(dx: -w * 0.08, dy: -w * 0.08)), with: .color(Theme.lamp.opacity(0.3)))
                        }
                        ctx.fill(Path(r), with: .color(lit ? Theme.lamp : Theme.deep))
                    }
                    let door = CGRect(x: w * 0.42, y: h * 0.74, width: w * 0.16, height: h * 0.2)
                    ctx.fill(Path(roundedRect: door, cornerRadius: w * 0.04), with: .color(lit ? Theme.gift : Theme.night))
                }
                .aspectRatio(1, contentMode: .fit)
                .opacity(unlocked ? 1 : 0.55)
                if pro {
                    Text("PRO").font(.system(size: 9, weight: .heavy, design: .rounded)).foregroundStyle(Theme.deep)
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(Capsule().fill(Theme.lamp))
                } else if !unlocked {
                    Image(systemName: "lock.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.mist)
                }
            }
            Text("\(stage.id)").font(Theme.number(13)).foregroundStyle(unlocked ? Theme.snow : Theme.mist)
            StarsRow(stars: record?.stars ?? 0, size: 9)
        }
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.night.opacity(record != nil ? 0.9 : 0.55)))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(stage.id) 軒目"))
        .accessibilityAddTraits(.isButton)
    }
}
