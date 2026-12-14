import SwiftUI

/// 道から開く 1 軒
struct PlayScreen: View {
    @State private var model: PlayModel

    init(stageID: Int) {
        _model = State(initialValue: PlayModel(stage: Catalog.stage(stageID)))
    }

    var body: some View { PlayView(model: model) }
}

struct PlayView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dismiss) private var dismiss
    let model: PlayModel
    @State private var recorded = false
    @State private var newBest = false

    var body: some View {
        ZStack {
            Theme.nightBackground().ignoresSafeArea()
            SnowField(count: 60, seed: 3).ignoresSafeArea()
            if sizeClass == .regular { wide } else { compact }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: model.eventID) {
            guard let e = model.event else { return }
            FeelTable.play(e)
            if e == .won { recordWin() }
        }
        .onAppear {
            if model.phase == .won { recorded = true }
        }
    }

    // MARK: 並び

    private var compact: some View {
        VStack(spacing: 6) {
            header.padding(.horizontal, 16)
            board
            if model.hintUnreachable {
                Text("ここからは配れない。もどすか、最初から。")
                    .font(Theme.body(13, weight: .bold)).foregroundStyle(Theme.lamp)
                    .frame(maxWidth: .infinity)
            } else {
                LegendLine(stage: model.stage).padding(.horizontal, 16)
            }
        }
        .padding(.top, 4)
        .safeAreaInset(edge: .bottom) {
            panel.padding(.horizontal, 16).padding(.bottom, 6).padding(.top, 4)
        }
    }

    private var wide: some View {
        HStack(spacing: 28) {
            Spacer(minLength: 0)
            board
                .aspectRatio(CGFloat(model.stage.width) / CGFloat(model.stage.height), contentMode: .fit)
            VStack(alignment: .leading, spacing: 18) {
                header
                LegendBlock()
                Spacer(minLength: 0)
                panel
            }
            .frame(width: 330)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
    }

    private var board: some View {
        BoardView(model: model, scarf: app.scarf, showNext: app.settings.showNext, interactive: model.phase == .playing) { action in
            model.act(action)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.snow)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.dusk))
            }
            .accessibilityLabel(Text("町へもどる"))
            .accessibilityIdentifier("play.back")
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(Catalog.name(model.stage)))
                    .font(Theme.title(20)).foregroundStyle(Theme.snow).lineLimit(1).minimumScaleFactor(0.7)
                if model.stage.isDaily {
                    Text("今夜だけの家").font(Theme.body(13)).foregroundStyle(Theme.mist)
                } else {
                    Text("\(model.stage.id) 軒目").font(Theme.body(13)).foregroundStyle(Theme.mist)
                }
            }
            Spacer(minLength: 4)
            GiftCount(placed: model.giftsPlaced, total: model.stage.pillows.count)
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(model.moves)").font(Theme.number(26)).foregroundStyle(Theme.snow)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: model.moves)
                Text("目標 \(model.stage.par) 手").font(Theme.body(12)).foregroundStyle(Theme.mist)
            }
            .accessibilityIdentifier("play.moves")
        }
    }

    @ViewBuilder
    private var panel: some View {
        switch model.phase {
        case .playing: controls
        case .caught(let i): caughtPanel(i)
        case .won: resultPanel
        }
    }

    // MARK: 操作

    private var controls: some View {
        HStack(spacing: 10) {
            SideButton(title: "もどす", systemImage: "arrow.uturn.backward", id: "main.undo", enabled: model.canUndo) {
                model.undo()
            }
            DPad(hintOn: !model.hint.isEmpty, hintLocked: !app.canHint) { model.act($0) } onHint: { hint() }
            SideButton(title: "待つ", systemImage: "hourglass", id: "main.wait", enabled: true) {
                model.act(.wait)
            }
        }
        .frame(height: 132)
    }

    private func hint() {
        guard app.canHint else {
            app.showPaywall = true
            return
        }
        app.useHintTrial()
        model.showHint()
    }

    private func caughtPanel(_ i: Int) -> some View {
        let kind = model.watchers.indices.contains(i) ? model.watchers[i].kind : .kid
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("!").font(Theme.title(18)).foregroundStyle(Theme.deep)
                    .frame(width: 28, height: 28).background(Circle().fill(Theme.lamp))
                Text(caughtLine(kind)).font(Theme.title(19)).foregroundStyle(Theme.snow)
                    .lineLimit(2).minimumScaleFactor(0.8)
            }
            Text("あわてない。1 手もどせば、そのまま続けられます。")
                .font(Theme.body(14)).foregroundStyle(Theme.frost)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                LampButton(title: "1 手もどす", systemImage: "arrow.uturn.backward", id: "main.rewind") { model.undo() }
                FrostButton(title: "最初から", systemImage: "arrow.counterclockwise", id: "main.restart") { model.restart() }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .leading)
        .background(PanelBackground())
    }

    private func caughtLine(_ kind: WatcherKind) -> LocalizedStringKey {
        switch kind {
        case .kid: "起きていた子と目が合った"
        case .cat: "猫に見つかった"
        case .dog: "犬に見つかった"
        }
    }

    private var resultPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                StarsRow(stars: model.stars, size: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(model.moves) 手で配った").font(Theme.title(19)).foregroundStyle(Theme.snow)
                    Text(resultNote).font(Theme.body(13)).foregroundStyle(Theme.frost)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                if let next = app.nextStage(after: model.stage) {
                    FrostButton(title: "もう一度", systemImage: "arrow.counterclockwise", id: "main.again") { again() }
                    LampButton(title: "次の家へ", systemImage: "chevron.right", id: "main.next") { go(next) }
                } else {
                    FrostButton(title: "もう一度", systemImage: "arrow.counterclockwise", id: "main.again") { again() }
                    LampButton(title: "町へもどる", systemImage: "house.fill", id: "main.home") { dismiss() }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .leading)
        .background(PanelBackground())
    }

    private var resultNote: LocalizedStringKey {
        let extra = model.moves - model.stage.par
        if extra <= 0 { return "最短の道。星 3 つ。ひやり \(model.closeCalls) 回" }
        return "最短より \(extra) 手多い（目標 \(model.stage.par) 手）。ひやり \(model.closeCalls) 回"
    }

    private func again() {
        recorded = false
        model.restart()
    }

    private func go(_ next: Stage) {
        if Catalog.isPro(next) && !app.isPro {
            app.showPaywall = true
            return
        }
        if !app.path.isEmpty { app.path[app.path.count - 1] = .play(next.id) }
    }

    private func recordWin() {
        guard !recorded else { return }
        recorded = true
        newBest = app.finish(model)
        let m = model
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.4))
            app.offerProIfEarned(m)
        }
    }
}

/// 下に固定する、大きな「もどす」「待つ」
struct SideButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    let id: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: systemImage).font(.system(size: 24, weight: .bold))
                Text(title).font(Theme.body(15, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .foregroundStyle(enabled ? Theme.snow : Theme.mist.opacity(0.6))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous)
                    .fill(Theme.dusk)
                    .overlay(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).stroke(Theme.frost.opacity(0.35), lineWidth: 1))
            )
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
        .accessibilityIdentifier(id)
    }
}

/// 十字のしのび足ボタン。まんなかは足あと（ヒント）
struct DPad: View {
    var hintOn: Bool
    var hintLocked: Bool
    let onMove: (Action) -> Void
    let onHint: () -> Void

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                Color.clear.frame(width: 50, height: 38)
                arrow(.n, "chevron.up", "main.up")
                Color.clear.frame(width: 50, height: 38)
            }
            GridRow {
                arrow(.w, "chevron.left", "main.left")
                Button(action: onHint) {
                    VStack(spacing: 1) {
                        Image(systemName: hintLocked ? "lock.fill" : "shoeprints.fill").font(.system(size: 15, weight: .bold))
                        Text("足あと").font(Theme.body(10, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .foregroundStyle(hintOn ? Theme.deep : Theme.lamp)
                    .frame(width: 50, height: 38)
                    .background(Circle().fill(hintOn ? Theme.lamp : Theme.night))
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("play.hint")
                arrow(.e, "chevron.right", "main.right")
            }
            GridRow {
                Color.clear.frame(width: 50, height: 38)
                arrow(.s, "chevron.down", "main.down")
                Color.clear.frame(width: 50, height: 38)
            }
        }
        .fixedSize()
    }

    private func arrow(_ d: Dir, _ icon: String, _ id: String) -> some View {
        Button { onMove(.move(d)) } label: {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(Theme.deep)
                .frame(width: 50, height: 38)
                .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.snow))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(Text(label(d)))
        .accessibilityIdentifier(id)
    }

    private func label(_ d: Dir) -> LocalizedStringKey {
        switch d {
        case .n: "上へ"
        case .e: "右へ"
        case .s: "下へ"
        case .w: "左へ"
        }
    }
}

struct PanelBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous)
            .fill(Theme.night.opacity(0.94))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).stroke(Theme.lamp.opacity(0.45), lineWidth: 1.2))
            .allowsHitTesting(false)
    }
}

/// 置いた贈り物の数（箱の形）
struct GiftCount: View {
    let placed: Int
    let total: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<total, id: \.self) { i in
                Image(systemName: i < placed ? "gift.fill" : "gift")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(i < placed ? Theme.lamp : Theme.mist)
                    .symbolEffect(.bounce, value: i < placed)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("贈り物 \(placed)/\(total)"))
    }
}

struct StarsRow: View {
    let stars: Int
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: size * 0.12) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < stars ? "star.fill" : "star")
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(i < stars ? Theme.lamp : Theme.mist.opacity(0.7))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("星 \(stars)"))
    }
}

/// 盤の下の 1 行の見方（最初の家では、やることの一文）
struct LegendLine: View {
    let stage: Stage

    var body: some View {
        Group {
            if stage.id == 1 {
                Text("煙突から入って、靴下の所に置き、煙突へもどる。黄色の光に入らない。")
            } else if stage.id == 2 {
                Text("点線は、次の手で光る所。待つと見張りだけが動く。")
            } else {
                Text("光＝見られている・点線＝次の手で光る・ぎぃ＝犬が振り向く・こたつ＝隠れる")
            }
        }
        .font(Theme.body(12, weight: .semibold))
        .foregroundStyle(Theme.frost)
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity)
    }
}

/// 広い画面の見方（絵つき）
struct LegendBlock: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            row(swatch: AnyView(RoundedRectangle(cornerRadius: 5).fill(Theme.lamp.opacity(0.6))), "見張りの光：入ると見つかる")
            row(swatch: AnyView(RoundedRectangle(cornerRadius: 5).stroke(Theme.lamp, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))), "点線：次の手で光る所")
            row(swatch: AnyView(Capsule().fill(Color(hex: 0x3B4F90)).overlay(Capsule().stroke(Theme.lamp.opacity(0.7), lineWidth: 1))), "きしむ床：近くの犬が振り向く")
            row(swatch: AnyView(RoundedRectangle(cornerRadius: 6).fill(Theme.kotatsu)), "こたつ：入っている間は見えない")
            row(swatch: AnyView(RoundedRectangle(cornerRadius: 3).fill(Color(hex: 0xE9DFC8)).overlay(RoundedRectangle(cornerRadius: 3).stroke(Theme.woodDark, lineWidth: 2)).frame(height: 9)), "ついたて：光をさえぎる")
        }
        .padding(14)
        .background(PanelBackground())
    }

    private func row(swatch: AnyView, _ text: LocalizedStringKey) -> some View {
        HStack(spacing: 10) {
            swatch.frame(width: 24, height: 20)
            Text(text).font(Theme.body(14)).foregroundStyle(Theme.snow).fixedSize(horizontal: false, vertical: true)
        }
    }
}
