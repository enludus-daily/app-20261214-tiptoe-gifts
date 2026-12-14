import StoreKit
import SwiftUI

/// Pro（買い切り）。価値を感じた直後（無料の 10 軒目を配った日・今夜の一軒で星 3 の日）と、鍵の家・足あと・設定から開く
struct PaywallView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    @State private var message: LocalizedStringKey?

    var body: some View {
        ZStack {
            Theme.nightBackground().ignoresSafeArea()
            SnowField(count: 80, seed: 21).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.snow)
                                .frame(width: 36, height: 36).background(Circle().fill(Theme.dusk))
                        }
                        .accessibilityLabel(Text("閉じる"))
                        .accessibilityIdentifier("paywall.close")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("夜を、もっと長く").font(Theme.title(30)).foregroundStyle(Theme.snow)
                        Text("しのび足の配達 Pro").font(Theme.body(15, weight: .bold)).foregroundStyle(Theme.lamp)
                    }
                    feature("house.lodge.fill", "あと 20 軒（11〜30 軒目）", "猫と犬がふえ、枕元が 2 つの家も。1 軒ずつ、最短の手数がある。")
                    feature("shoeprints.fill", "足あと", "つまったら、ここからの最短の 3 手を光らせる。何度でも。")
                    feature("paintpalette.fill", "マフラーの色 4 つ", "もみの緑・灯の金・冬空の青。")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("今夜の一軒と 1〜10 軒目は、ずっと無料。").font(Theme.body(14, weight: .semibold)).foregroundStyle(Theme.snow)
                        Text("買い切り。月ごとの支払いはありません。家族で共有できます。").font(Theme.body(13)).foregroundStyle(Theme.frost)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let message {
                        Text(message).font(Theme.body(14, weight: .semibold)).foregroundStyle(Theme.lamp)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    if app.isPro {
                        LampButton(title: "Pro を使っています", systemImage: "checkmark", id: "main.buy") { dismiss() }
                    } else {
                        LampButton(title: buyTitle, systemImage: "gift.fill", id: "main.buy") { buy() }
                            .disabled(busy)
                    }
                    Button("購入を復元") { restore() }
                        .font(Theme.body(14, weight: .semibold))
                        .foregroundStyle(Theme.frost)
                        .accessibilityIdentifier("paywall.restore")
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
        }
        .task { if app.store.loadState == .idle { await app.store.load() } }
    }

    private var product: Product? { app.store.products.first }

    private var buyTitle: LocalizedStringKey {
        if let product { return "\(product.displayPrice) で買う（1 回だけ）" }
        return "¥480 で買う（1 回だけ）"
    }

    private func feature(_ icon: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.deep)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.lamp))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.title(17)).foregroundStyle(Theme.snow)
                Text(detail).font(Theme.body(14)).foregroundStyle(Theme.frost).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PanelBackground())
    }

    private func buy() {
        guard let product else {
            message = "いまは App Store につながりません。少しあとでもう一度。"
            return
        }
        busy = true
        Task {
            let outcome = await app.store.purchase(product)
            busy = false
            switch outcome {
            case .purchased:
                Feel.shared.play(.chime)
                Feel.shared.notify(.success)
                dismiss()
            case .pending: message = "承認を待っています。"
            case .cancelled: break
            case .failed: message = "買えませんでした。もう一度お試しください。"
            }
        }
    }

    private func restore() {
        Task {
            await app.store.restore()
            message = app.isPro ? "Pro をもどしました。" : "もどせる購入は見つかりませんでした。"
        }
    }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            ZStack {
                Theme.nightBackground().ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        section("音と振動") {
                            Toggle("足音と鈴の音", isOn: $app.settings.sound)
                            Toggle("振動", isOn: $app.settings.haptics)
                            Toggle("次の手で光る所（点線）を見せる", isOn: $app.settings.showNext)
                        }
                        section("マフラーの色") {
                            HStack(spacing: 12) {
                                ForEach(Scarf.allCases, id: \.self) { s in
                                    Button {
                                        if s.isPro && !app.isPro { app.showPaywall = true } else { app.progress.scarf = s; app.save() }
                                    } label: {
                                        VStack(spacing: 4) {
                                            Circle().fill(Color(hex: s.hex)).frame(width: 34, height: 34)
                                                .overlay(Circle().stroke(Theme.snow, lineWidth: app.scarf == s ? 3 : 0))
                                                .overlay {
                                                    if s.isPro && !app.isPro { Image(systemName: "lock.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.deep) }
                                                }
                                            Text(LocalizedStringKey(s.label)).font(Theme.body(11)).foregroundStyle(Theme.frost).lineLimit(1).minimumScaleFactor(0.6)
                                        }
                                        .frame(maxWidth: .infinity)
                                    }
                                }
                            }
                        }
                        section("Pro") {
                            Button(app.isPro ? LocalizedStringKey("Pro を使っています") : LocalizedStringKey("Pro について")) { app.showPaywall = true }
                                .accessibilityIdentifier("settings.pro")
                            Button("購入を復元") { Task { await app.store.restore() } }
                        }
                        section("記録") {
                            Text("記録はこの端末の中だけに残ります。アカウント・広告・解析はありません。")
                                .font(Theme.body(14)).foregroundStyle(Theme.frost)
                                .fixedSize(horizontal: false, vertical: true)
                            Button("はじめの案内をもう一度") {
                                dismiss()
                                app.showOnboarding = true
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle(Text("設定"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }.accessibilityIdentifier("settings.close")
                }
            }
        }
        .tint(Theme.lamp)
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(Theme.title(16)).foregroundStyle(Theme.lamp)
            content()
                .font(Theme.body(15))
                .foregroundStyle(Theme.snow)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PanelBackground())
    }
}
