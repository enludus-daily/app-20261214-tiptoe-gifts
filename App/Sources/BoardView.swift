import SwiftUI

/// 盤のマスと画面の位置
struct BoardGeometry: Equatable {
    let tile: CGFloat
    let origin: CGPoint
    let columns: Int
    let rows: Int

    var size: CGSize { CGSize(width: tile * CGFloat(columns), height: tile * CGFloat(rows)) }
    var frame: CGRect { CGRect(origin: origin, size: size) }

    func rect(_ p: Pt) -> CGRect {
        CGRect(x: origin.x + CGFloat(p.x) * tile, y: origin.y + CGFloat(p.y) * tile, width: tile, height: tile)
    }

    func center(_ p: Pt) -> CGPoint {
        CGPoint(x: origin.x + (CGFloat(p.x) + 0.5) * tile, y: origin.y + (CGFloat(p.y) + 0.5) * tile)
    }

    /// 盤を画面の幅いっぱいに（縦に入らないときだけ高さに合わせる）。まわりに外壁のぶんの余白
    static func fit(_ size: CGSize, columns: Int, rows: Int, margin: CGFloat) -> BoardGeometry {
        let tile = max(4, min((size.width - margin * 2) / CGFloat(columns), (size.height - margin * 2) / CGFloat(rows)))
        let w = tile * CGFloat(columns), h = tile * CGFloat(rows)
        return BoardGeometry(tile: tile, origin: CGPoint(x: (size.width - w) / 2, y: (size.height - h) / 2), columns: columns, rows: rows)
    }
}

/// 屋根を外して上から見た、雪の夜の家と見張りと主人公
struct BoardView: View {
    let model: PlayModel
    var scarf: Scarf = .red
    var showNext = true
    var interactive = true
    var onAction: (Action) -> Void = { _ in }

    var body: some View {
        GeometryReader { proxy in
            let g = BoardGeometry.fit(proxy.size, columns: model.stage.width, rows: model.stage.height, margin: 12)
            ZStack(alignment: .topLeading) {
                HouseLayer(stage: model.stage, gifts: model.state.gifts, geo: g)
                    .equatable()
                ConeLayer(now: model.cones, next: showNext ? model.nextCones : [], caughtBy: model.caughtBy, geo: g)
                    .equatable()
                TrailLayer(trail: model.trail, hint: model.hintCells, geo: g)
                    .equatable()
                ForEach(Array(model.watchers.enumerated()), id: \.offset) { i, w in
                    WatcherSprite(kind: w.kind, facing: w.facing, alarmed: model.caughtBy == i)
                        .frame(width: g.tile, height: g.tile)
                        .position(g.center(w.at))
                        .animation(.easeInOut(duration: 0.24), value: w)
                }
                PlayerSprite(scarf: scarf, facing: model.facing, carrying: !model.allPlaced,
                             hidden: model.stage.tile(model.state.pos) == .kotatsu, caught: model.caughtBy != nil)
                    .frame(width: g.tile, height: g.tile)
                    .position(g.center(model.state.pos))
                    .animation(.spring(response: 0.24, dampingFraction: 0.72), value: model.state.pos)
                if let e = model.event {
                    EventPop(event: e, geo: g, at: model.state.pos)
                        .id(model.eventID)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onEnded { v in
                guard interactive else { return }
                let t = v.translation
                if hypot(t.width, t.height) > 22 {
                    onAction(.move(abs(t.width) > abs(t.height) ? (t.width > 0 ? .e : .w) : (t.height > 0 ? .s : .n)))
                    return
                }
                let c = g.center(model.state.pos)
                let dx = v.location.x - c.x, dy = v.location.y - c.y
                if abs(dx) < g.tile * 0.5 && abs(dy) < g.tile * 0.5 {
                    onAction(.wait)
                } else {
                    onAction(.move(abs(dx) > abs(dy) ? (dx > 0 ? .e : .w) : (dy > 0 ? .s : .n)))
                }
            })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("家の中"))
            .accessibilityIdentifier("board")
        }
    }
}

/// 家（決まった絵。盤と置いた贈り物が変わったときだけ描き直す）
struct HouseLayer: View, Equatable {
    let stage: Stage
    let gifts: Int
    let geo: BoardGeometry

    nonisolated static func == (a: HouseLayer, b: HouseLayer) -> Bool { a.stage.id == b.stage.id && a.gifts == b.gifts && a.geo == b.geo }

    var body: some View {
        Canvas { ctx, _ in
            let s = geo.tile
            let house = geo.frame
            // 雪の積もった外壁と、外にこぼれる窓の灯
            let outer = house.insetBy(dx: -s * 0.2, dy: -s * 0.2)
            ctx.fill(Path(roundedRect: outer.offsetBy(dx: 0, dy: s * 0.12), cornerRadius: s * 0.2), with: .color(Theme.deep.opacity(0.6)))
            ctx.fill(Path(roundedRect: outer, cornerRadius: s * 0.2), with: .color(Theme.frost))
            for x in stride(from: 1, to: stage.width, by: 2) {
                let r = CGRect(x: house.minX + CGFloat(x) * s + s * 0.2, y: outer.minY + s * 0.03, width: s * 0.6, height: s * 0.14)
                ctx.fill(Path(roundedRect: r.insetBy(dx: -s * 0.08, dy: -s * 0.06), cornerRadius: s * 0.08), with: .color(Theme.lamp.opacity(0.25)))
                ctx.fill(Path(roundedRect: r, cornerRadius: s * 0.04), with: .color(Theme.lamp))
            }
            ctx.fill(Path(house), with: .color(Theme.floor))
            // 床板
            var planks = Path()
            var y = house.minY + s / 3
            while y < house.maxY - 1 {
                planks.move(to: CGPoint(x: house.minX, y: y))
                planks.addLine(to: CGPoint(x: house.maxX, y: y))
                y += s / 3
            }
            ctx.stroke(planks, with: .color(Theme.plank), lineWidth: 1)

            for yy in 0..<stage.height {
                for xx in 0..<stage.width {
                    let p = Pt(xx, yy)
                    draw(stage.tile(p), at: p, in: &ctx)
                }
            }
            // ベッド（縦に 2 マス）
            for (top, _) in bedPairs() { drawBed(top, in: &ctx) }
        }
        .allowsHitTesting(false)
    }

    private func bedPairs() -> [(Pt, Pt)] {
        var out: [(Pt, Pt)] = []
        for x in 0..<stage.width {
            var y = 0
            while y < stage.height {
                if stage.tile(Pt(x, y)) == .bed, stage.tile(Pt(x, y + 1)) == .bed {
                    out.append((Pt(x, y), Pt(x, y + 1)))
                    y += 2
                } else {
                    y += 1
                }
            }
        }
        return out
    }

    private func draw(_ tile: Tile, at p: Pt, in ctx: inout GraphicsContext) {
        let s = geo.tile
        let r = geo.rect(p)
        switch tile {
        case .wall:
            ctx.fill(Path(r.insetBy(dx: -0.5, dy: -0.5)), with: .color(Theme.frost))
            // 雪の積もった壁の上（となりの壁・外壁へつなげる）
            let band = s * 0.34
            let c = CGPoint(x: r.midX, y: r.midY)
            ctx.fill(Path(roundedRect: CGRect(x: c.x - band / 2, y: c.y - band / 2, width: band, height: band), cornerRadius: band / 2), with: .color(Theme.snow))
            for d in Dir.allCases {
                let n = Pt(p.x + d.dx, p.y + d.dy)
                let outside = n.x < 0 || n.y < 0 || n.x >= stage.width || n.y >= stage.height
                guard outside || stage.tile(n) == .wall else { continue }
                let len = s / 2 + (outside ? s * 0.2 : 0)
                let seg = CGRect(x: d.dx == 0 ? c.x - band / 2 : (d.dx > 0 ? c.x : c.x - len),
                                 y: d.dy == 0 ? c.y - band / 2 : (d.dy > 0 ? c.y : c.y - len),
                                 width: d.dx == 0 ? band : len, height: d.dy == 0 ? band : len)
                ctx.fill(Path(seg), with: .color(Theme.snow))
            }
        case .chimney:
            let hearth = r.insetBy(dx: s * 0.06, dy: s * 0.06)
            ctx.fill(Path(roundedRect: hearth, cornerRadius: s * 0.1), with: .color(Color(hex: 0x6A3B33)))
            var bricks = Path()
            for k in 1...3 {
                let yy = hearth.minY + hearth.height * CGFloat(k) / 4
                bricks.move(to: CGPoint(x: hearth.minX, y: yy))
                bricks.addLine(to: CGPoint(x: hearth.maxX, y: yy))
            }
            ctx.stroke(bricks, with: .color(Color(hex: 0x4A2722)), lineWidth: 1)
            let mouth = r.insetBy(dx: s * 0.22, dy: s * 0.22)
            ctx.fill(Path(roundedRect: mouth, cornerRadius: s * 0.12), with: .color(Color(hex: 0x1C0F12)))
            ctx.fill(Path(ellipseIn: mouth.insetBy(dx: s * 0.06, dy: s * 0.1).offsetBy(dx: 0, dy: s * 0.08)),
                     with: .radialGradient(Gradient(colors: [Theme.lamp, Theme.ember, Theme.ember.opacity(0)]),
                                           center: CGPoint(x: mouth.midX, y: mouth.maxY - s * 0.1), startRadius: 0, endRadius: s * 0.32))
        case .pillow:
            ctx.fill(Path(roundedRect: r.insetBy(dx: s * 0.1, dy: s * 0.1), cornerRadius: s * 0.2), with: .color(Theme.plank))
            let i = stage.pillows.firstIndex(of: p) ?? 0
            if gifts >> i & 1 == 1 {
                let box = CGRect(x: r.midX - s * 0.22, y: r.midY - s * 0.18, width: s * 0.44, height: s * 0.38)
                ctx.fill(Path(roundedRect: box, cornerRadius: s * 0.05), with: .color(Theme.gift))
                ctx.fill(Path(CGRect(x: box.midX - s * 0.04, y: box.minY, width: s * 0.08, height: box.height)), with: .color(Theme.lamp))
                ctx.fill(Path(CGRect(x: box.minX, y: box.midY - s * 0.04, width: box.width, height: s * 0.08)), with: .color(Theme.lamp))
                ctx.fill(Path(ellipseIn: CGRect(x: box.midX - s * 0.15, y: box.minY - s * 0.1, width: s * 0.14, height: s * 0.12)), with: .color(Theme.lamp))
                ctx.fill(Path(ellipseIn: CGRect(x: box.midX + s * 0.01, y: box.minY - s * 0.1, width: s * 0.14, height: s * 0.12)), with: .color(Theme.lamp))
            } else {
                let ring = Path(ellipseIn: r.insetBy(dx: s * 0.16, dy: s * 0.16))
                ctx.stroke(ring, with: .color(Theme.lamp.opacity(0.9)), style: StrokeStyle(lineWidth: max(1.5, s * 0.04), dash: [s * 0.08, s * 0.06]))
                // 靴下
                var sock = Path()
                let o = CGPoint(x: r.midX - s * 0.06, y: r.midY - s * 0.16)
                sock.addRoundedRect(in: CGRect(x: o.x, y: o.y, width: s * 0.13, height: s * 0.24), cornerSize: CGSize(width: s * 0.03, height: s * 0.03))
                sock.addRoundedRect(in: CGRect(x: o.x - s * 0.08, y: o.y + s * 0.16, width: s * 0.21, height: s * 0.11), cornerSize: CGSize(width: s * 0.05, height: s * 0.05))
                ctx.fill(sock, with: .color(Theme.snow))
                ctx.fill(Path(CGRect(x: o.x - 0.5, y: o.y, width: s * 0.13 + 1, height: s * 0.06)), with: .color(Theme.gift))
            }
        case .screen:
            // ついたて（上から見た 3 枚の屏風。灯を通さない）
            let bar = CGRect(x: r.minX + s * 0.06, y: r.midY - s * 0.13, width: s * 0.88, height: s * 0.26)
            ctx.fill(Path(roundedRect: bar.offsetBy(dx: 0, dy: s * 0.06), cornerRadius: s * 0.06), with: .color(Theme.deep.opacity(0.5)))
            for k in 0..<3 {
                let w = bar.width / 3
                let panel = CGRect(x: bar.minX + CGFloat(k) * w, y: bar.minY + (k == 1 ? -s * 0.04 : s * 0.04), width: w - 1, height: bar.height)
                ctx.fill(Path(roundedRect: panel, cornerRadius: s * 0.04), with: .color(Theme.woodDark))
                ctx.fill(Path(roundedRect: panel.insetBy(dx: s * 0.035, dy: s * 0.05), cornerRadius: s * 0.02), with: .color(Color(hex: 0xE9DFC8)))
            }
        case .table:
            let top = r.insetBy(dx: s * 0.12, dy: s * 0.12)
            ctx.fill(Path(ellipseIn: top.offsetBy(dx: 0, dy: s * 0.05)), with: .color(Theme.deep.opacity(0.45)))
            ctx.fill(Path(ellipseIn: top), with: .color(Theme.wood))
            ctx.stroke(Path(ellipseIn: top.insetBy(dx: s * 0.06, dy: s * 0.06)), with: .color(Theme.woodDark), lineWidth: 1)
            let flame = CGRect(x: r.midX - s * 0.06, y: r.midY - s * 0.08, width: s * 0.12, height: s * 0.16)
            ctx.fill(Path(ellipseIn: flame.insetBy(dx: -s * 0.12, dy: -s * 0.12)), with: .color(Theme.lamp.opacity(0.25)))
            ctx.fill(Path(ellipseIn: flame), with: .color(Theme.lamp))
        case .kotatsu:
            let quilt = r.insetBy(dx: s * 0.04, dy: s * 0.04)
            ctx.fill(Path(roundedRect: quilt, cornerRadius: s * 0.16), with: .color(Theme.kotatsu))
            ctx.stroke(Path(roundedRect: quilt.insetBy(dx: s * 0.06, dy: s * 0.06), cornerRadius: s * 0.12), with: .color(Color(hex: 0xE59A6E)), lineWidth: 1)
            let top = r.insetBy(dx: s * 0.2, dy: s * 0.2)
            ctx.fill(Path(roundedRect: top, cornerRadius: s * 0.05), with: .color(Theme.wood))
            ctx.fill(Path(ellipseIn: CGRect(x: top.midX - s * 0.08, y: top.midY - s * 0.08, width: s * 0.16, height: s * 0.16)), with: .color(Theme.ember))
        case .creak:
            let board = CGRect(x: r.minX + 1, y: r.midY - s * 0.17, width: s - 2, height: s * 0.34)
            ctx.fill(Path(board), with: .color(Color(hex: 0x3B4F90)))
            var crack = Path()
            crack.move(to: CGPoint(x: r.minX + s * 0.2, y: board.midY - s * 0.06))
            crack.addLine(to: CGPoint(x: r.minX + s * 0.35, y: board.midY + s * 0.05))
            crack.addLine(to: CGPoint(x: r.minX + s * 0.5, y: board.midY - s * 0.04))
            crack.addLine(to: CGPoint(x: r.minX + s * 0.66, y: board.midY + s * 0.06))
            crack.addLine(to: CGPoint(x: r.minX + s * 0.8, y: board.midY - s * 0.03))
            ctx.stroke(crack, with: .color(Theme.lamp.opacity(0.75)), style: StrokeStyle(lineWidth: max(1.2, s * 0.03), lineCap: .round, lineJoin: .round))
        case .floor, .bed:
            break
        }
    }

    private func drawBed(_ top: Pt, in ctx: inout GraphicsContext) {
        let s = geo.tile
        let r = geo.rect(top).union(geo.rect(Pt(top.x, top.y + 1))).insetBy(dx: s * 0.08, dy: s * 0.06)
        ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: s * 0.06), cornerRadius: s * 0.14), with: .color(Theme.deep.opacity(0.45)))
        ctx.fill(Path(roundedRect: r, cornerRadius: s * 0.14), with: .color(Theme.woodDark))
        let mattress = r.insetBy(dx: s * 0.06, dy: s * 0.06)
        ctx.fill(Path(roundedRect: mattress, cornerRadius: s * 0.1), with: .color(Theme.snow))
        // 枕と、眠る子
        let pillow = CGRect(x: mattress.minX + s * 0.06, y: mattress.minY + s * 0.05, width: mattress.width - s * 0.12, height: s * 0.3)
        ctx.fill(Path(roundedRect: pillow, cornerRadius: s * 0.1), with: .color(Theme.frost))
        let head = CGRect(x: mattress.midX - s * 0.15, y: pillow.minY + s * 0.02, width: s * 0.3, height: s * 0.3)
        ctx.fill(Path(ellipseIn: head), with: .color(Theme.skin))
        var cap = Path()
        cap.move(to: CGPoint(x: head.minX - s * 0.02, y: head.midY))
        cap.addQuadCurve(to: CGPoint(x: head.maxX + s * 0.02, y: head.midY), control: CGPoint(x: head.midX, y: head.minY - s * 0.14))
        cap.addLine(to: CGPoint(x: head.maxX + s * 0.14, y: head.minY - s * 0.02))
        cap.closeSubpath()
        ctx.fill(cap, with: .color(Theme.quiltLight))
        ctx.fill(Path(ellipseIn: CGRect(x: head.maxX + s * 0.08, y: head.minY - s * 0.08, width: s * 0.1, height: s * 0.1)), with: .color(Theme.snow))
        // 閉じた目
        var eyes = Path()
        eyes.move(to: CGPoint(x: head.midX - s * 0.08, y: head.midY + s * 0.03))
        eyes.addLine(to: CGPoint(x: head.midX - s * 0.03, y: head.midY + s * 0.03))
        eyes.move(to: CGPoint(x: head.midX + s * 0.03, y: head.midY + s * 0.03))
        eyes.addLine(to: CGPoint(x: head.midX + s * 0.08, y: head.midY + s * 0.03))
        ctx.stroke(eyes, with: .color(Theme.woodDark), lineWidth: max(1, s * 0.025))
        // 掛けぶとん（しま）
        let quilt = CGRect(x: mattress.minX, y: pillow.maxY + s * 0.02, width: mattress.width, height: mattress.maxY - pillow.maxY - s * 0.02)
        ctx.fill(Path(roundedRect: quilt, cornerRadius: s * 0.1), with: .color(Theme.quilt))
        var stripes = Path()
        var yy = quilt.minY + s * 0.18
        while yy < quilt.maxY - s * 0.05 {
            stripes.move(to: CGPoint(x: quilt.minX + s * 0.05, y: yy))
            stripes.addLine(to: CGPoint(x: quilt.maxX - s * 0.05, y: yy))
            yy += s * 0.22
        }
        ctx.stroke(stripes, with: .color(Theme.quiltLight), lineWidth: max(1, s * 0.035))
        // すやすや
        ctx.draw(Text("z").font(.system(size: s * 0.22, weight: .heavy, design: .rounded)).foregroundStyle(Theme.lamp),
                 at: CGPoint(x: r.maxX + s * 0.02, y: r.minY + s * 0.04))
    }
}

/// 見張りの光（いま：黄色の面、次のターン：点線）
struct ConeLayer: View, Equatable {
    let now: [[Pt]]
    let next: [[Pt]]
    let caughtBy: Int?
    let geo: BoardGeometry

    var body: some View {
        Canvas { ctx, _ in
            let s = geo.tile
            let nowSet = Set(now.joined())
            for (i, cells) in now.enumerated() {
                let alarm = caughtBy == i
                for p in cells {
                    let r = geo.rect(p).insetBy(dx: 1.5, dy: 1.5)
                    let color = alarm ? Theme.ember : Theme.lamp
                    ctx.fill(Path(roundedRect: r, cornerRadius: s * 0.2), with: .color(color.opacity(0.58)))
                    ctx.stroke(Path(roundedRect: r.insetBy(dx: 1, dy: 1), cornerRadius: s * 0.18), with: .color(color.opacity(0.9)), lineWidth: 1.2)
                }
            }
            let nextOnly = Set(next.joined()).subtracting(nowSet)
            for p in nextOnly {
                let r = geo.rect(p).insetBy(dx: s * 0.12, dy: s * 0.12)
                ctx.stroke(Path(roundedRect: r, cornerRadius: s * 0.16), with: .color(Theme.lamp.opacity(0.7)),
                           style: StrokeStyle(lineWidth: max(1.2, s * 0.035), dash: [s * 0.09, s * 0.07]))
            }
        }
        .allowsHitTesting(false)
    }
}

/// 雪の足あと（歩いた所）と、足あとのヒント（次の 3 手）
struct TrailLayer: View, Equatable {
    let trail: [Pt]
    let hint: [Pt]
    let geo: BoardGeometry

    var body: some View {
        Canvas { ctx, _ in
            let s = geo.tile
            for p in Set(trail) {
                let c = geo.center(p)
                for dx in [-0.09, 0.09] {
                    let r = CGRect(x: c.x + s * dx - s * 0.05, y: c.y - s * 0.08 + (dx > 0 ? s * 0.06 : 0), width: s * 0.1, height: s * 0.15)
                    ctx.fill(Path(ellipseIn: r), with: .color(Theme.snow.opacity(0.3)))
                }
            }
            for (k, p) in hint.enumerated() {
                let r = geo.rect(p).insetBy(dx: s * 0.24, dy: s * 0.24)
                ctx.fill(Path(ellipseIn: r.insetBy(dx: -s * 0.08, dy: -s * 0.08)), with: .color(Theme.lamp.opacity(0.25)))
                ctx.fill(Path(ellipseIn: r), with: .color(Theme.lamp))
                ctx.draw(Text("\(k + 1)").font(.system(size: s * 0.26, weight: .heavy, design: .rounded)).foregroundStyle(Theme.deep),
                         at: CGPoint(x: r.midX, y: r.midY))
            }
        }
        .allowsHitTesting(false)
    }
}

/// 見張り（上から見た子ども・猫・犬）。右向きに描いて回す
struct WatcherSprite: View {
    let kind: WatcherKind
    let facing: Dir
    var alarmed = false

    var body: some View {
        ZStack {
            Canvas { ctx, size in
                let s = size.width
                ctx.translateBy(x: s / 2, y: s / 2)
                ctx.rotate(by: .radians(facing.angle))
                func ell(_ cx: CGFloat, _ cy: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
                    Path(ellipseIn: CGRect(x: (cx - w / 2) * s, y: (cy - h / 2) * s, width: w * s, height: h * s))
                }
                ctx.fill(ell(0, 0.05, 0.7, 0.55), with: .color(Theme.deep.opacity(0.35)))
                switch kind {
                case .kid:
                    ctx.fill(ell(-0.06, 0, 0.42, 0.6), with: .color(Theme.pajama))
                    ctx.fill(ell(-0.2, -0.2, 0.16, 0.14), with: .color(Theme.pajama))
                    ctx.fill(ell(-0.2, 0.2, 0.16, 0.14), with: .color(Theme.pajama))
                    ctx.fill(ell(0.13, 0, 0.36, 0.36), with: .color(Theme.skin))
                    ctx.fill(ell(0.06, 0, 0.3, 0.36), with: .color(Theme.woodDark))
                    ctx.fill(ell(0.27, -0.07, 0.06, 0.06), with: .color(Theme.deep))
                    ctx.fill(ell(0.27, 0.07, 0.06, 0.06), with: .color(Theme.deep))
                case .cat:
                    var tail = Path()
                    tail.move(to: CGPoint(x: -0.22 * s, y: 0))
                    tail.addQuadCurve(to: CGPoint(x: -0.42 * s, y: 0.16 * s), control: CGPoint(x: -0.42 * s, y: -0.08 * s))
                    ctx.stroke(tail, with: .color(Theme.catFur), style: StrokeStyle(lineWidth: 0.07 * s, lineCap: .round))
                    ctx.fill(ell(-0.05, 0, 0.5, 0.3), with: .color(Theme.catFur))
                    var ears = Path()
                    ears.move(to: CGPoint(x: 0.2 * s, y: -0.06 * s)); ears.addLine(to: CGPoint(x: 0.3 * s, y: -0.2 * s)); ears.addLine(to: CGPoint(x: 0.32 * s, y: -0.04 * s))
                    ears.move(to: CGPoint(x: 0.2 * s, y: 0.06 * s)); ears.addLine(to: CGPoint(x: 0.3 * s, y: 0.2 * s)); ears.addLine(to: CGPoint(x: 0.32 * s, y: 0.04 * s))
                    ctx.fill(ears, with: .color(Theme.catFur))
                    ctx.fill(ell(0.26, 0, 0.26, 0.26), with: .color(Theme.catFur))
                    ctx.fill(ell(0.32, -0.05, 0.06, 0.06), with: .color(Theme.deep))
                    ctx.fill(ell(0.32, 0.05, 0.06, 0.06), with: .color(Theme.deep))
                    ctx.stroke(ell(-0.05, 0, 0.3, 0.12), with: .color(Color(hex: 0x8C93AE)), lineWidth: 0.025 * s)
                case .dog:
                    ctx.fill(ell(-0.36, 0, 0.14, 0.08), with: .color(Theme.dogFur))
                    ctx.fill(ell(-0.06, 0, 0.56, 0.4), with: .color(Theme.dogFur))
                    ctx.fill(ell(0.24, 0, 0.3, 0.3), with: .color(Theme.dogFur))
                    ctx.fill(ell(0.2, -0.17, 0.16, 0.1), with: .color(Theme.wood))
                    ctx.fill(ell(0.2, 0.17, 0.16, 0.1), with: .color(Theme.wood))
                    ctx.fill(ell(0.39, 0, 0.08, 0.08), with: .color(Theme.deep))
                    ctx.fill(ell(0.3, -0.06, 0.05, 0.05), with: .color(Theme.deep))
                    ctx.fill(ell(0.3, 0.06, 0.05, 0.05), with: .color(Theme.deep))
                }
            }
            if alarmed {
                Text("!")
                    .font(Theme.title(22))
                    .foregroundStyle(Theme.deep)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Theme.lamp))
                    .offset(y: -22)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .allowsHitTesting(false)
    }
}

/// 主人公（小さな影、色は赤いマフラーだけ）
struct PlayerSprite: View {
    let scarf: Scarf
    let facing: Dir
    var carrying = true
    var hidden = false
    var caught = false

    var body: some View {
        Canvas { ctx, size in
            let s = size.width
            ctx.translateBy(x: s / 2, y: s / 2)
            ctx.rotate(by: .radians(facing.angle))
            func ell(_ cx: CGFloat, _ cy: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: (cx - w / 2) * s, y: (cy - h / 2) * s, width: w * s, height: h * s))
            }
            ctx.opacity = hidden ? 0.55 : 1
            ctx.fill(ell(0, 0.04, 0.62, 0.62), with: .color(Theme.deep.opacity(0.35)))
            if carrying {
                ctx.fill(ell(-0.24, 0, 0.34, 0.38), with: .color(Color(hex: 0xE8D7AE)))
                ctx.stroke(ell(-0.24, 0, 0.34, 0.38), with: .color(Color(hex: 0xB79F6E)), lineWidth: 1)
            }
            ctx.fill(ell(0, 0, 0.5, 0.5), with: .color(Color(hex: 0x101634)))
            ctx.stroke(ell(0, 0, 0.5, 0.5), with: .color(Theme.snow.opacity(0.9)), lineWidth: max(1.2, s * 0.03))
            // マフラー
            ctx.stroke(ell(0.02, 0, 0.36, 0.36), with: .color(Color(hex: scarf.hex)), lineWidth: s * 0.07)
            var tail = Path()
            tail.move(to: CGPoint(x: -0.12 * s, y: 0.12 * s))
            tail.addQuadCurve(to: CGPoint(x: -0.38 * s, y: 0.2 * s), control: CGPoint(x: -0.26 * s, y: 0.06 * s))
            ctx.stroke(tail, with: .color(Color(hex: scarf.hex)), style: StrokeStyle(lineWidth: s * 0.07, lineCap: .round))
            // 目（向いている方）
            ctx.fill(ell(0.15, -0.07, 0.07, 0.07), with: .color(caught ? Theme.lamp : Theme.snow))
            ctx.fill(ell(0.15, 0.07, 0.07, 0.07), with: .color(caught ? Theme.lamp : Theme.snow))
        }
        .scaleEffect(caught ? 1.12 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.4), value: caught)
        .allowsHitTesting(false)
    }
}

/// 一瞬だけ出る札（ぎぃ・ひやり・置いた）
struct EventPop: View {
    let event: PlayModel.Event
    let geo: BoardGeometry
    let at: Pt
    @State private var shown = false

    var body: some View {
        if let l = label {
            Text(l.0)
                .font(Theme.title(max(12, geo.tile * 0.3)))
                .foregroundStyle(Theme.deep)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(l.1))
                .fixedSize()
                .position(x: geo.center(at).x, y: geo.center(at).y - geo.tile * (shown ? 0.85 : 0.55))
                .opacity(shown ? 0 : 1)
                .onAppear { withAnimation(.easeOut(duration: 0.9).delay(0.25)) { shown = true } }
        }
    }

    private var label: (LocalizedStringKey, Color)? {
        switch event {
        case .creak: ("ぎぃ…", Theme.lamp)
        case .closeCall: ("ひやり", Theme.frost)
        case .gift: ("そっと置いた", Theme.lamp)
        default: nil
        }
    }
}
