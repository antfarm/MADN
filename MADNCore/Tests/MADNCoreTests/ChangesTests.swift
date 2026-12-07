import Testing
@testable import MADNCore

@Suite("The changes")
struct Changes {

    @Test("starting the game reports the starting player")
    func start() throws {
        var state = try Rules.makeState(players: [.one, .two], player: .two)
        let changes = try Rules.execute(.game(.start), on: &state)

        #expect(changes == [.started(with: .two)])
    }

    @Test("a roll that allows a move reports the die")
    func rollWithMove() throws {
        var state = try Rules.makeState(pieces: [.one: ["05"], .two: ["15"]], player: .one)
        let changes = try Rules.execute(.player(.roll(.three)), on: &state)

        #expect(changes == [.rolled(.three)])
    }

    @Test("a roll without a move but with tries left reports that the player could not move")
    func rollWithTriesLeft() throws {
        var state = try Rules.makeState(pieces: [.one: ["0A"], .two: ["1A"]], player: .one)
        let changes = try Rules.execute(.player(.roll(.three)), on: &state)

        #expect(changes == [.rolled(.three), .couldNotMove])
    }

    @Test("a 6 without a move reports that the player could not move and keeps the turn")
    func sixWithoutMove() throws {
        var state = try Rules.makeState(pieces: [.one: ["0b"], .two: ["1A"]], player: .one)
        let changes = try Rules.execute(.player(.roll(.six)), on: &state)

        #expect(changes == [.rolled(.six), .couldNotMove])
    }

    @Test("a roll without a move and without tries left reports that the player could not move and passes the turn")
    func rollWithoutMove() throws {
        var state = try Rules.makeState(pieces: [.one: ["0b"], .two: ["1A"]], player: .one)
        let changes = try Rules.execute(.player(.roll(.three)), on: &state)

        #expect(changes == [.rolled(.three), .couldNotMove, .turnPassed(to: .two)])
    }

    @Test("a move reports the move and passes the turn")
    func move() throws {
        var state = try Rules.makeState(pieces: [.one: ["05"], .two: ["15"]], player: .one, die: .three)
        let changes = try Rules.execute(.player(.move(from: "05", to: "08")), on: &state)

        #expect(changes == [.moved(from: "05", to: "08", capturedTo: nil), .turnPassed(to: .two)])
    }

    @Test("a move after a 6 reports the move and keeps the turn")
    func moveAfterSix() throws {
        var state = try Rules.makeState(pieces: [.one: ["05"], .two: ["15"]], player: .one, die: .six)
        let changes = try Rules.execute(.player(.move(from: "05", to: "11")), on: &state)

        #expect(changes == [.moved(from: "05", to: "11", capturedTo: nil)])
    }

    @Test("a capturing move reports where the captured piece went")
    func capture() throws {
        var state = try Rules.makeState(pieces: [.one: ["05"], .two: ["08"]], player: .one, die: .three)
        let changes = try Rules.execute(.player(.move(from: "05", to: "08")), on: &state)

        #expect(changes == [.moved(from: "05", to: "08", capturedTo: "1A"), .turnPassed(to: .two)])
    }

    @Test("a finishing move reports the finish, passes the turn and pauses the game")
    func finish() throws {
        var state = try Rules.makeState(pieces: [.one: ["0b", "0c", "0d", "34"], .two: ["15"], .three: ["25"]], player: .one, die: .six)
        let changes = try Rules.execute(.player(.move(from: "34", to: "0a")), on: &state)

        #expect(changes == [.moved(from: "34", to: "0a", capturedTo: nil), .finished(.one), .turnPassed(to: .two), .paused])
    }

    @Test("the last finishing move reports the finish and ends the game")
    func lastFinish() throws {
        var state = try Rules.makeState(pieces: [.one: ["0b", "0c", "0d", "39"]], player: .one, die: .one)
        let changes = try Rules.execute(.player(.move(from: "39", to: "0a")), on: &state)

        #expect(changes == [.moved(from: "39", to: "0a", capturedTo: nil), .finished(.one), .over])
    }

    @Test("resuming reports that the game resumed")
    func resume() throws {
        var state = try Rules.makeState(pieces: [.one: ["0b", "0c", "0d", "34"], .two: ["15"], .three: ["25"]], player: .one)
            .rolled(.six)
            .moved("34")
        let changes = try Rules.execute(.game(.resume), on: &state)

        #expect(changes == [.resumed])
    }

    @Test("ending the game reports that it is over")
    func end() throws {
        var state = try Rules.makeState(pieces: [.one: ["05"], .two: ["15"]], player: .one)
        let changes = try Rules.execute(.game(.end), on: &state)

        #expect(changes == [.over])
    }
}
