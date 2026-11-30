import SwiftUI
import MADNCore

@Observable
final class GameViewModel {

    // Game state

    private var model: Game {
        didSet {
            if model.isOver { Game.deleteSaved() }
            else { model.save() }
        }
    }

    var players: Set<Game.Player> { model.players }

    var isStarted: Bool { model.isStarted }

    var canRoll: Bool {
        model.actions.contains { action in
            if case .roll = action { true } else { false }
        }
    }

    func canMove(from field: Game.Field) -> Bool {
        target(from: field) != nil
    }

    // Display state

    private let animator: Animator

    private var displayed: DisplayState { animator.state }

    var isAnimating: Bool { animator.isAnimating }

    var dieRotation: Double { displayed.dieRotation }

    var player: Game.Player { displayed.player }

    var die: Int? { displayed.die }

    var isPaused: Bool { displayed.isPaused }

    var isOver: Bool { displayed.isOver }

    func hasPiece(at field: Game.Field) -> Bool {
        displayed.piece(at: field) != nil
    }

    // Initialization

    init(game model: Game = try! Game()) {
        self.model = model
        animator = Animator(game: model)
    }

    convenience init(players: Set<Game.Player>, player: Game.Player? = nil) {
        self.init(game: try! Game(players: players, player: player))
    }

    // Game actions

    func roll() {
        execute(.player(.roll(.random())))
    }

    func move(from field: Game.Field) {
        execute(.player(.move(from: field, to: target(from: field)!)))
    }

    private func target(from field: Game.Field) -> Game.Field? {
        for case .move(field, let target) in model.actions {
            return target
        }

        return nil
    }

    // Game commands

    func start() {
        execute(.game(.start))
    }

    func resume() {
        execute(.game(.resume))
    }

    func end() {
        execute(.game(.end))
    }

    private func execute(_ command: Game.Command) {
        do {
            #if DEBUG
            if case .player = command {
                print("ACTIONS")
                print(model.actions.reduce("") { (result, action) in result + "\t\(action)\n"}, terminator: "" )
            }
            print("EXECUTE")
            print("\t\(command)")
            #endif

            let before = DisplayState(game: model)
            let changes = try model.execute(command)
            let after = animator.display(changes, from: before)

            #if DEBUG
            print("CHANGES")
            print(changes.reduce("") { (result, change) in result + "\t\(change)\n"} )
            #endif

            assert(after == DisplayState(game: model), "changes incomplete")
        } catch {
            print(error)
        }
    }

    // Board topology

    func isTrackField(_ field: Game.Field) -> Bool {
        field.isTrack
    }

    // Board grid layout

    let cellsPerSide = BoardLayout.cellsPerSide

    func field(row: Int, column: Int) -> Game.Field? {
        BoardLayout.field(row: row, column: column)
    }

    var connectedCells: [(row: Int, column: Int)] {
        displayed.player.path.compactMap { BoardLayout.cell(of: $0) }
    }

    // Player colors

    private static let playerColors = [Color.yellow, .blue, .red, .green]

    func color(for player: Game.Player) -> Color {
        Self.playerColors[player.rawValue]
    }

    func fieldColor(at field: Game.Field) -> Color? {
        guard let owner = field.owner else { return nil }

        return color(for: owner)
    }

    func pieceColor(at field: Game.Field) -> Color? {
        guard let player = displayed.piece(at: field) else { return nil }

        return color(for: player)
    }

    // Die placement

    private static let playerCorners: [Alignment] = [.bottomLeading, .topLeading, .topTrailing, .bottomTrailing]

    func corner(for player: Game.Player) -> Alignment {
        Self.playerCorners[player.rawValue]
    }

    func rotation(for player: Game.Player) -> Angle {
        .degrees(Double(player.rawValue) * 90)
    }
}
