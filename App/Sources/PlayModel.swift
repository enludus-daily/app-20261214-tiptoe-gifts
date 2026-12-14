import Foundation
import Observation

/// 1 軒を遊ぶ間の状態（画面から切り離してテストする）
@MainActor
@Observable
final class PlayModel {
    enum Phase: Equatable {
        case playing
        /// 見つかった（見つけた見張りの番号）
        case caught(Int)
        case won
    }

    /// 手応えの合図（画面が受けて、動き・振動・音にする）
    enum Event: Equatable {
        case step, wait, bump, creak(Pt), gift, closeCall, caught, won, undo
    }

    let stage: Stage
    private(set) var state: GameState
    private(set) var history: [GameState] = []
    private(set) var phase: Phase = .playing
    /// いまの見張りの光（見張りごと）
    private(set) var cones: [[Pt]] = []
    /// 次のターンの見張りの光（待ったときに届く所）
    private(set) var nextCones: [[Pt]] = []
    private(set) var event: Event?
    private(set) var eventID = 0
    private(set) var closeCalls = 0
    /// 主人公の向き（最後に動いた向き）
    private(set) var facing: Dir = .s
    /// 足あと：次に進む手（光らせる）
    private(set) var hint: [Action] = []
    /// 足あとを出したが、ここからは届かない
    private(set) var hintUnreachable = false

    init(stage: Stage) {
        self.stage = stage
        state = stage.initial
        refresh()
    }

    var moves: Int { state.t }
    var stars: Int { phase == .won ? stage.stars(moves: moves) : 0 }
    var giftsPlaced: Int { stage.pillows.indices.filter { state.gifts >> $0 & 1 == 1 }.count }
    var allPlaced: Bool { state.gifts == stage.allGifts }
    var watchers: [Watcher] { stage.watchers(t: state.t, dogs: state.dogs) }
    var trail: [Pt] { history.map(\.pos) }
    var canUndo: Bool { !history.isEmpty }
    var seenNow: Set<Pt> { Set(cones.joined()) }
    var seenNext: Set<Pt> { Set(nextCones.joined()) }
    var caughtBy: Int? { if case .caught(let i) = phase { i } else { nil } }

    /// 1 手。動けたら true
    @discardableResult
    func act(_ action: Action) -> Bool {
        guard phase == .playing else { return false }
        guard let r = stage.step(state, action) else {
            emit(.bump)
            return false
        }
        let (ns, res) = r
        let hadGifts = state.gifts
        if case .move(let d) = action { facing = d }
        history.append(state)
        state = ns
        refresh()
        advanceHint(action)
        switch res {
        case .caught(let i):
            phase = .caught(i)
            emit(.caught)
        case .win:
            phase = .won
            emit(.won)
        case .ok:
            if ns.gifts != hadGifts {
                emit(.gift)
            } else if action != .wait, stage.tile(ns.pos) == .creak {
                emit(.creak(ns.pos))
            } else if isCloseCall {
                closeCalls += 1
                emit(.closeCall)
            } else {
                emit(action == .wait ? .wait : .step)
            }
        }
        return true
    }

    /// 1 手もどす（見つかったときも、これで続けられる）
    func undo() {
        guard let last = history.popLast() else { return }
        state = last
        phase = .playing
        hint = []
        hintUnreachable = false
        refresh()
        emit(.undo)
    }

    func restart() {
        state = stage.initial
        history = []
        phase = .playing
        closeCalls = 0
        hint = []
        hintUnreachable = false
        refresh()
        emit(.undo)
    }

    /// 足あと：ここからの最短の手の、はじめの 3 手を光らせる
    func showHint() {
        guard phase == .playing else { return }
        if let path = stage.solve(from: state) {
            hint = Array(path.prefix(3))
            hintUnreachable = false
        } else {
            hint = []
            hintUnreachable = true
        }
    }

    /// 足あとの手のマス（光らせる場所）
    var hintCells: [Pt] {
        var p = state.pos
        var out: [Pt] = []
        for a in hint {
            if case .move(let d) = a { p = p.moved(d) }
            out.append(p)
        }
        return out
    }

    /// 撮影・テスト用：手をまとめて進める（合図は出さない）
    func replay(_ actions: [Action]) {
        for a in actions where phase == .playing { act(a) }
        event = nil
    }

    /// 見張りの光のすぐ隣（上下左右）を、見つからずに歩いた
    private var isCloseCall: Bool {
        guard stage.tile(state.pos) != .kotatsu else { return false }
        let seen = seenNow
        return Dir.allCases.contains { seen.contains(state.pos.moved($0)) }
    }

    private func advanceHint(_ action: Action) {
        if hint.first == action { hint.removeFirst() } else { hint = [] }
    }

    private func refresh() {
        cones = stage.cones(t: state.t, dogs: state.dogs)
        nextCones = stage.cones(t: state.t + 1, dogs: state.dogs)
    }

    private func emit(_ e: Event) {
        event = e
        eventID += 1
    }
}
