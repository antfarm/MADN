extension Game {

    typealias Move = (from: Field, to: Field)

    public enum Control: Equatable {
        case start
        case resume
        case end
    }

    public enum Action: Equatable {
        case roll(DieValue)
        case move(from: Field, to: Field)
    }

    public enum Command: Equatable {
        case game(Control)
        case player(Action)
    }

    public enum Change: Equatable {
        case started(with: Player)
        case rolled(DieValue)
        case couldNotMove
        case moved(from: Field, to: Field, capturedTo: Field?)
        case finished(Player)
        case turnPassed(to: Player)
        case paused
        case resumed
        case over
    }

    enum Rules {

        static func initialPieces(for players: Set<Player>) throws -> PiecePositions {
            guard players.count >= 2 else {
                throw GameError.tooFewPlayers
            }

            return Dictionary(uniqueKeysWithValues: players.map { ($0, Set($0.outFields)) })
        }

        static func makeState(players: Set<Player>, player: Player? = nil) throws -> State {
            let board = try Board(pieces: initialPieces(for: players))

            return State(board: board,
                         player: try startingPlayer(player, on: board),
                         phase: .notStarted)
        }

        // for tests and previews
        static func makeState(pieces: PiecePositions, player: Player? = nil, die: DieValue? = nil) throws -> State {
            let board = try Board(pieces: pieces)

            let phase: Phase = if let die {
                .moving(die)
            }
            else {
                .rolling(triesLeft: 3)
            }

            var state = State(board: board,
                              player: try startingPlayer(player, on: board),
                              phase: phase)

            state.finishedPlayers = Player.allCases.filter { player in
                state.players.contains(player) && hasPlayerFinished(player, in: state)
            }

            if isGameOver(in: state) {
                state.phase = .over
            }
            else if hasPlayerFinished(in: state) {
                advanceTurn(in: &state)
                state.phase = .paused
            }
            else if die == nil {
                state.phase = .rolling(triesLeft: triesForTurn(in: state))
            }

            return state
        }

        private static func startingPlayer(_ player: Player?, on board: Board) throws -> Player {
            guard let player = player ?? Player.allCases.first(where: board.players.contains),
                  board.players.contains(player)
            else {
                throw GameError.startingPlayerNotInGame
            }

            return player
        }

        static func activePlayers(in state: State) -> Set<Player> {
            state.players.subtracting(finishedPlayers(in: state))
        }

        static func finishedPlayers(in state: State) -> [Player] {
            state.finishedPlayers
        }

        static func hasPlayerFinished(in state: State) -> Bool {
            hasPlayerFinished(state.player, in: state)
        }

        static func hasPlayerFinished(_ player: Player, in state: State) -> Bool {
            let pieces = state.board.pieces(for: player)

            return pieces == Set(player.homeFields.suffix(pieces.count))
        }

        static func isGameOver(in state: State) -> Bool {
            activePlayers(in: state).isEmpty
        }

        enum Phase: Codable {
            case notStarted
            case rolling(triesLeft: Int)
            case moving(DieValue)
            case paused
            case over
        }

        static func actions(in state: State) -> [Action] {
            switch state.phase {
            case .notStarted:
                []
            case .rolling:
                DieValue.allCases.map(Action.roll)
            case .moving(let die):
                possibleMoves(with: die, in: state).map { move in
                    .move(from: move.from, to: move.to)
                }
            case .paused, .over:
                []
            }
        }

        static func execute(_ command: Command, on state: inout State) throws -> [Change] {
            if case .player(let action) = command, !actions(in: state).contains(action) {
                throw GameError.actionNotOffered
            }

            let result: (phase: Phase, changes: [Change])

            switch (state.phase, command) {

            // Game commands

            case (.notStarted, .game(.start)):
                result = (phase: .rolling(triesLeft: triesForTurn(in: state)),
                          changes: [.started(with: state.player)])

            case (_, .game(.start)):
                throw GameError.alreadyStarted


            case (.paused, .game(.resume)):
                result = (phase: .rolling(triesLeft: triesForTurn(in: state)),
                          changes: [.resumed])

            case (_, .game(.resume)):
                throw GameError.notPaused

            case (_, .game(.end)):
                result = (phase: .over,
                          changes: [.over])

            // Player actions

            case (.rolling, .player(.roll(let die))) where !possibleMoves(with: die, in: state).isEmpty:
                result = (phase: .moving(die),
                          changes: [.rolled(die)])

            case (.rolling(let triesLeft), .player(.roll(let die))) where triesLeft > 1:
                result = (phase: .rolling(triesLeft: triesLeft - 1),
                          changes: [.rolled(die), .couldNotMove])

            case (.rolling, .player(.roll(.six))):
                result = (phase: .rolling(triesLeft: triesForTurn(in: state)),
                          changes: [.rolled(.six), .couldNotMove])

            case (.rolling, .player(.roll(let die))):
                advanceTurn(in: &state)

                result = (phase: .rolling(triesLeft: triesForTurn(in: state)),
                          changes: [.rolled(die), .couldNotMove, .turnPassed(to: state.player)])

            case (.moving(let die), .player(.move(let from, let to))):
                let outField = capture(at: to, in: &state)
                try! state.board.move(from: from, to: to)

                let changes: [Change] = [.moved(from: from, to: to, capturedTo: outField)]

                if hasPlayerFinished(in: state) {
                    state.finishedPlayers.append(state.player)
                }

                switch die {
                case _ where isGameOver(in: state):
                    result = (phase: .over,
                              changes: changes + [.finished(state.player), .over])

                case _ where hasPlayerFinished(in: state):
                    let finishedPlayer = state.player
                    advanceTurn(in: &state)

                    result = (phase: .paused,
                              changes: changes + [.finished(finishedPlayer), .turnPassed(to: state.player), .paused])

                case .six:
                    result = (phase: .rolling(triesLeft: triesForTurn(in: state)),
                              changes: changes)

                default:
                    advanceTurn(in: &state)

                    result = (phase: .rolling(triesLeft: triesForTurn(in: state)),
                              changes: changes + [.turnPassed(to: state.player)])

                }

            case (_, .player):
                throw GameError.actionNotOffered
            }

            state.phase = result.phase

            return result.changes
        }

        private static func capture(at field: Field, in state: inout State) -> Field? {
            guard let opponent = state.board.player(at: field) else { return nil }

            let outField = opponent.outFields.first(where: state.board.isEmpty)!
            try! state.board.move(from: field, to: outField)

            return outField
        }

        private static func advanceTurn(in state: inout State) {
            let nextPlayer = state.player.next
            state.player = [nextPlayer, nextPlayer.next, nextPlayer.next.next, state.player]
                .first(where: activePlayers(in: state).contains)!
        }

        static func nextPlayer(after player: Player) -> Player {
            Player.allCases[(player.rawValue + 1) % Player.allCases.count]
        }

        private static func possibleMoves(with die: DieValue, in state: State) -> [Move] {
            let pieces = state.board.pieces(for: state.player)

            // Moves that bring a piece in with a 6...

            let outPieces = pieces.filter(\.isOut)

            let bringInMoves: [Move] = die == .six
                ? outPieces.map { (from: $0, to: state.player.startField) }
                : []

            // Moves on the track...

            let trackPieces = pieces.subtracting(outPieces)
            let path = state.player.path

            let trackMoves: [Move] = trackPieces
                .map { try! state.player.stepsTravelled(to: $0) }
                // not moving past the last field in the home row
                .filter { steps in steps + die.rawValue < path.count }
                // not passing a piece in the home row
                .filter { steps in
                    path[steps + 1 ..< steps + die.rawValue]
                        .filter(\.isHome)
                        .allSatisfy(state.board.isEmpty)
                }
                .map { steps in (from: path[steps], to: path[steps + die.rawValue]) }

            // ...that would not land on one of the player's own pieces

            let possibleMoves = (bringInMoves + trackMoves)
                .filter { state.board.player(at: $0.to) != state.player }

            // Mandatory moves

            let mandatoryMoves = MandatoryMoveCondition.allCases.lazy
                .map { condition in
                    possibleMoves.filter { condition.applies(to: $0, in: state) }
                }
                .first { !$0.isEmpty }

            return mandatoryMoves ?? possibleMoves
        }

        private enum MandatoryMoveCondition: CaseIterable {
            case bringingIn
            case clearingStart
            case capturing

            func applies(to move: Move, in state: State) -> Bool {
                switch self {
                case .bringingIn: move.from.isOut

                case .clearingStart:
                    state.board.pieces(for: state.player).contains(where: \.isOut)
                        && move.from == state.player.startField

                case .capturing: !state.board.isEmpty(move.to)
                }
            }
        }

        static func triesForTurn(in state: State) -> Int {
            assert(!hasPlayerFinished(in: state), "a finished player gets no turn")

            let pieces = state.board.pieces(for: state.player)
            let homePieces = pieces.filter(\.isHome)

            let hasPieceInPlay = pieces.contains(where: \.isTrack) // some on the track
                || homePieces != Set(state.player.homeFields.suffix(homePieces.count)) // some in the home row can still move

            return hasPieceInPlay ? 1 : 3
        }
    }
}
