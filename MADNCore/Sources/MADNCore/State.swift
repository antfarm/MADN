extension Game {

    struct State: Codable {
        var board: Board
        var player: Player
        var phase: Rules.Phase
        var finishedPlayers: [Player] = []

        var players: Set<Player> { board.players }

        var die: DieValue? {
            if case .moving(let die) = phase { die } else { nil }
        }

        var isStarted: Bool {
            if case .notStarted = phase { false } else { true }
        }

        var isOver: Bool {
            if case .over = phase { true } else { false }
        }

        var isPaused: Bool {
            if case .paused = phase { true } else { false }
        }

    }

    public enum Player: Int, CaseIterable, Sendable, Codable {
        case one, two, three, four

        var next: Player {
            Player.allCases[(rawValue + 1) % Player.allCases.count]
        }
    }

    public enum DieValue: Int, CaseIterable, Sendable, Codable {
        case one = 1, two, three, four, five, six

        public static func random() -> DieValue {
            allCases.randomElement()!
        }
    }
}
