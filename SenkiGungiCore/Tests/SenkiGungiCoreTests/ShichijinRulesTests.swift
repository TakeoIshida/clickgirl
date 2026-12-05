import XCTest
@testable import SenkiGungiCore

final class ShichijinRulesTests: XCTestCase {
    let engine = ShichijinRulesEngine()
    func q(_ text: String) -> Square { Square(notation: text)! }
    func move(_ from: String, _ to: String) -> ShichijinMove { .init(from: q(from), to: q(to)) }

    func testDraftJSONMatchesEngineContract() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("outputs/senki_gungi/game_design/RULES_DRAFT_V0_1.json"))
        let draft = try GameDataLoader.decode(ShichijinRulesDraft.self, from: data)
        try draft.validateForEngine()
        XCTAssertEqual(draft.status, engine.draftStatus)
        XCTAssertEqual(draft.ruleSetId, engine.ruleSetID)
    }

    func testTierInitialPositionsAndRepresentativeMoves() throws {
        let intro = try engine.initialPosition(seed: 1, ruleTier: .intro)
        XCTAssertEqual(intro.boardSize, 5); XCTAssertEqual(intro.pieces.filter { $0.side == .red }.count, 4)
        XCTAssertTrue(engine.legalMoves(in: intro).contains(move("A1", "A2")))
        let basic = try engine.initialPosition(seed: 1, ruleTier: .basic)
        XCTAssertEqual(basic.pieces.filter { $0.side == .red }.count, 6)
        XCTAssertTrue(engine.legalMoves(in: basic).contains(move("B1", "B3")))
        for tier in [RuleTier.advanced, .official] {
            let state = try engine.initialPosition(seed: 1, ruleTier: tier)
            XCTAssertEqual(state.pieces.filter { $0.side == .red }.count, 8)
            XCTAssertTrue(engine.legalMoves(in: state).contains(move("B2", "B3")))
        }
    }

    func testFriendlyDestinationAndJumpAreIllegal() throws {
        let state = try engine.initialPosition(seed: 1, ruleTier: .official)
        XCTAssertFalse(engine.legalMoves(in: state).contains(move("D1", "D2")))
        XCTAssertThrowsError(try engine.applying(move("D1", "D2"), to: state))
        let blocked = ShichijinState(ruleTier: .official, sideToMove: .red, pieces: [
            .init(side: .red, kind: .sovereign, square: q("G1")), .init(side: .red, kind: .general, square: q("A1")),
            .init(side: .red, kind: .lancer, square: q("A2")), .init(side: .blue, kind: .sovereign, square: q("G7"))
        ], seed: 1)
        XCTAssertFalse(engine.legalMoves(in: blocked).contains(move("A1", "A3")))
    }

    func testScoutCaptureDirectionAndMandatoryPromotion() throws {
        let pieces = [
            ShichijinPiece(side: .red, kind: .sovereign, square: q("D1")),
            ShichijinPiece(side: .blue, kind: .sovereign, square: q("D7")),
            ShichijinPiece(side: .red, kind: .scout, square: q("B6")),
            ShichijinPiece(side: .blue, kind: .lancer, square: q("C7")),
            ShichijinPiece(side: .blue, kind: .lancer, square: q("B7"))
        ]
        let state = ShichijinState(ruleTier: .official, sideToMove: .red, pieces: pieces, seed: 1)
        let legal = engine.legalMoves(in: state)
        XCTAssertTrue(legal.contains(.init(from: q("B6"), to: q("C7"), promotion: true, capture: .lancer)))
        XCTAssertFalse(legal.contains(move("B6", "B7")))
        let next = try engine.applying(.init(from: q("B6"), to: q("C7"), promotion: true, capture: .lancer), to: state)
        XCTAssertEqual(next.piece(at: q("C7"))?.kind, .vanguard)
    }

    func testCheckmateAndStalemateAreDistinct() {
        let kings = [ShichijinPiece(side: .red, kind: .sovereign, square: q("C4")), ShichijinPiece(side: .blue, kind: .sovereign, square: q("A5"))]
        let mate = ShichijinState(ruleTier: .intro, sideToMove: .blue, pieces: kings + [.init(side: .red, kind: .general, square: q("A3"))], seed: 1)
        XCTAssertEqual(engine.status(of: mate), .checkmate(loser: .blue))
        let stale = ShichijinState(ruleTier: .intro, sideToMove: .blue, pieces: kings + [
            .init(side: .red, kind: .general, square: q("B4")), .init(side: .red, kind: .scout, square: q("A4"))
        ], seed: 1)
        XCTAssertEqual(engine.status(of: stale), .draw(.stalemate))
    }

    func testThreefoldRepetition() throws {
        var state = ShichijinState(ruleTier: .official, sideToMove: .red, pieces: [
            .init(side: .red, kind: .sovereign, square: q("A1")), .init(side: .red, kind: .general, square: q("B1")),
            .init(side: .blue, kind: .sovereign, square: q("G7"))
        ], seed: 1)
        state.repetitionCounts[engine.positionKey(state)] = 1
        for _ in 0..<2 {
            state = try engine.applying(move("B1", "B2"), to: state)
            state = try engine.applying(move("G7", "F7"), to: state)
            state = try engine.applying(move("B2", "B1"), to: state)
            state = try engine.applying(move("F7", "G7"), to: state)
        }
        XCTAssertEqual(state.outcome, .adjudicated(winner: .red))
    }

    func testNoProgressAndTimeoutAPIs() throws {
        var state = ShichijinState(ruleTier: .official, sideToMove: .red, pieces: [
            .init(side: .red, kind: .sovereign, square: q("A1")), .init(side: .red, kind: .general, square: q("B1")),
            .init(side: .blue, kind: .sovereign, square: q("G7"))
        ], seed: 1)
        state.noProgressPly = 59
        state = try engine.applying(move("B1", "B2"), to: state)
        XCTAssertEqual(state.outcome, .adjudicated(winner: .red))
        var timed = ShichijinState(ruleTier: .official, sideToMove: .red, pieces: state.pieces, seed: 1, clocks: .init(redMilliseconds: 0, blueMilliseconds: 1))
        timed = engine.adjudicatingClock(timed)
        XCTAssertEqual(timed.outcome, .timeout(loser: .red))
    }
}

final class ShichijinCPUTests: XCTestCase {
    private let engine = ShichijinRulesEngine()

    func testCPUChoiceIsLegalAndReproducible() throws {
        let state = try engine.initialPosition(seed: 42, ruleTier: .basic)
        let opponent = try XCTUnwrap(loadOpponent())
        let cpu = ShichijinCPU()
        let first = try XCTUnwrap(cpu.chooseMove(in: state, difficulty: .master, opponent: opponent))
        let second = try XCTUnwrap(cpu.chooseMove(in: state, difficulty: .master, opponent: opponent))
        XCTAssertTrue(engine.legalMoves(in: state).contains(first))
        XCTAssertEqual(first, second)
    }

    func testEveryOpponentChoosesALegalOpeningMove() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("outputs/senki_gungi/CPU_OPPONENTS.json"))
        let catalog = try GameDataLoader.decode(OpponentCatalog.self, from: data)
        let cpu = ShichijinCPU()
        let state = try engine.initialPosition(seed: 2026, ruleTier: .official)
        let legal = Set(engine.legalMoves(in: state))

        XCTAssertEqual(catalog.opponents.count, 14)
        for opponent in catalog.opponents {
            let choice = try XCTUnwrap(cpu.chooseMove(in: state, difficulty: .normal, opponent: opponent), opponent.id)
            XCTAssertTrue(legal.contains(choice), "\(opponent.id) selected an illegal move")
        }
    }

    func testAllRuleTiersAndDifficultiesProduceLegalMoves() throws {
        let opponent = try XCTUnwrap(loadOpponent())
        let cpu = ShichijinCPU()
        for tier in RuleTier.allCases {
            let state = try engine.initialPosition(seed: 99, ruleTier: tier)
            let legal = Set(engine.legalMoves(in: state))
            XCTAssertFalse(legal.isEmpty, "\(tier) has no opening moves")
            for difficulty in Difficulty.allCases {
                let choice = try XCTUnwrap(cpu.chooseMove(in: state, difficulty: difficulty, opponent: opponent))
                XCTAssertTrue(legal.contains(choice), "\(tier)/\(difficulty) selected an illegal move")
            }
        }
    }

    private func loadOpponent() -> Opponent? {
        let json = """
        {"order":1,"id":"test","cpuId":"cpu_test","name":"Test","epithet":"Test","faction":"blue","archetype":"balanced","strength":"none","weakness":"none","searchDepth":2,"thinkTimeMs":1,"mistakeRate":0.1,"choiceNoise":0,"adaptation":0,"openingMemoryPlies":0,"weights":{"aggression":5,"defense":5,"center":5,"material":5,"development":5,"risk":5}}
        """
        return try? JSONDecoder().decode(Opponent.self, from: Data(json.utf8))
    }
}
