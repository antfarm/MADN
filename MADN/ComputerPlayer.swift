import MADNCore

struct ComputerPlayer {

    private typealias Position = [Game.Field: Game.Player]

    private typealias Candidate = (action: Game.Action, position: Position)

    private let game: Game

    private let player: Game.Player

    init(game: Game) {
        self.game = game
        player = game.player
    }

    func chooseAction() -> Game.Action? {
        guard game.actions.count > 1 else {
            return game.actions.first
        }

        let candidates = game.actions.map { action in
            (action: action, position: position(after: action))
        }

        // Dummy behavior: Choose random action
        let action = candidates.randomElement()?.action

        return action
    }

    private func position(after action: Game.Action) -> Position {
        var game = self.game
        try! game.execute(.player(action))

        return Dictionary(uniqueKeysWithValues: Game.Field.allCases.compactMap { field in
            guard let player = game.player(at: field) else { return nil }
            return (field, player)
        })
    }
}
