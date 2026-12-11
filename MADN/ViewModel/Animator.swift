import SwiftUI
import MADNCore

extension GameViewModel {

    // Decouples the model state from the display state: the model changes immediately,
    // the animator displays the reported changes over time, as frames of display states.
    // This way, the model state is always valid when it is serialized, and the
    // animator needs no knowledge of the rules.

    struct DisplayState: Equatable {
        private(set) var player: Game.Player
        private(set) var die: Int?
        private(set) var dieRotation = 0.0
        private var pieces: [Game.Field: Game.Player]

        private(set) var isPaused: Bool
        private(set) var isOver: Bool

        init(game: Game) {
            player = game.player
            die = game.die?.rawValue

            pieces = Dictionary(uniqueKeysWithValues: Game.Field.allCases.compactMap { field in
                guard let player = game.player(at: field) else { return nil }
                return (field, player)
            })

            isPaused = game.isPaused
            isOver = game.isOver
        }

        func piece(at field: Game.Field) -> Game.Player? {
            pieces[field]
        }

        func withPlayer(_ player: Game.Player) -> DisplayState {
            var state = self
            state.player = player
            return state
        }

        func withDie(_ die: Game.DieValue?) -> DisplayState {
            var state = self
            state.die = die?.rawValue
            return state
        }

        func withDieRotation(_ dieRotation: Double) -> DisplayState {
            var state = self
            state.dieRotation = dieRotation
            return state
        }

        func withPieceRemoved(at field: Game.Field) -> DisplayState {
            var state = self
            state.pieces[field] = nil
            return state
        }

        func withPieceReplaced(at field: Game.Field, player: Game.Player) -> DisplayState {
            var state = self
            state.pieces[field] = player
            return state
        }

        func withPaused(_ isPaused: Bool) -> DisplayState {
            var state = self
            state.isPaused = isPaused
            return state
        }

        func withOver(_ isOver: Bool) -> DisplayState {
            var state = self
            state.isOver = isOver
            return state
        }
    }

    @Observable
    final class Animator {

        typealias DisplayFrame = (state: DisplayState, duration: Double)

        private(set) var state: DisplayState
        private(set) var isAnimating = false

        private var animation: Task<Void, Never>?

        init(game: Game) {
            state = DisplayState(game: game)
        }

        func display(_ changes: [Game.Change], from before: DisplayState) -> DisplayState {
            let frames = changes.reduce(into: [(state: before, duration: 0.0)]) { frames, change in
                frames += Self.frames(applying: change, to: frames.last!.state)
            }

            animate(sequence: frames)

            return frames.last!.state
        }

        func waitForAnimation() async {
            await animation?.value
        }

        private static func frames(applying change: Game.Change, to state: DisplayState) -> [DisplayFrame] {
            switch change {
            case .rolled(let die):
                [(state: state.withDie(die).withDieRotation(360), duration: 1.0),
                 (state: state.withDie(die).withDieRotation(0), duration: 0.0)]

            case .couldNotMove:
                [(state: state, duration: 0.7),
                 (state: state.withDie(nil), duration: 0.2)]

            case .moved(let from, let to, let capturedTo):
                moveStates(from: from, to: to, capturedTo: capturedTo, of: state)
                    .map { state in (state: state, duration: 0.2) }

            case .turnPassed(let player):
                [(state: state.withPlayer(player).withDie(nil), duration: 0.2)]

            case .paused:
                [(state: state.withPaused(true), duration: 0.0)]

            case .resumed:
                [(state: state.withPaused(false), duration: 0.0)]

            case .over:
                [(state: state.withPaused(false).withOver(true).withDie(nil), duration: 0.0)]

            case .started, .finished:
                []
            }
        }

        private static func moveStates(from: Game.Field, to: Game.Field, capturedTo: Game.Field?, of state: DisplayState) -> [DisplayState] {
            let passedFields = from.isOut
                ? []
                : Array(state.player.path.drop { $0 != from }.prefix { $0 != to }.dropFirst())

            let liftedState = state.withPieceRemoved(at: from)

            let stepStates = passedFields.map { field in
                liftedState.withPieceReplaced(at: field, player: state.player)
            }

            let landedState = (capturedTo == nil
                ? liftedState
                : liftedState.withPieceReplaced(at: capturedTo!, player: capturedTo!.owner!)
            )
            .withPieceReplaced(at: to, player: state.player)
            .withDie(nil)

            return stepStates + [landedState]
        }

        private func animate(sequence frames: [DisplayFrame]) {
            animation?.cancel()
            isAnimating = true

            animation = Task {
                defer {
                    if !Task.isCancelled { isAnimating = false }
                }

                for frame in frames {
                    guard !Task.isCancelled else { return }

                    let curve: Animation = frame.state.dieRotation != state.dieRotation
                        ? .easeInOut(duration: frame.duration)
                        : .linear(duration: frame.duration)

                    withAnimation(curve) { state = frame.state }
                    try? await Task.sleep(for: .seconds(frame.duration))
                }
            }
        }
    }
}
