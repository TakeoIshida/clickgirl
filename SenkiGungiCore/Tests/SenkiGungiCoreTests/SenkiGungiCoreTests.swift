import XCTest
@testable import SenkiGungiCore

final class SenkiGungiCoreTests: XCTestCase {
    private var projectRoot: URL { URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent() }
    private func data(_ relative: String) throws -> Data { try Data(contentsOf: projectRoot.appendingPathComponent(relative)) }

    func testRealOpponentAndDialogueDataDecode() throws {
        let opponents = try GameDataLoader.decode(OpponentCatalog.self, from: data("outputs/senki_gungi/CPU_OPPONENTS.json"))
        try opponents.validate()
        XCTAssertEqual(opponents.opponents.count, 14)
        let dialogue = try GameDataLoader.decode(DialogueCatalog.self, from: data("outputs/senki_gungi/game_design/CHARACTER_DIALOGUE.json"))
        XCTAssertEqual(dialogue.characters.count, 14)
        let tactical = try GameDataLoader.decode(TacticalDialogueCatalog.self, from: data("outputs/senki_gungi/game_design/TACTICAL_DIALOGUE.json"))
        XCTAssertEqual(tactical.characters.count, 14)
        XCTAssertTrue(tactical.characters.allSatisfy { $0.reactions.capture.count == 2 && $0.reactions.threatened.count == 2 && $0.reactions.check.count == 2 && $0.reactions.promotion.count == 2 })
    }

    func testAssetResolverUsesProductionThenPrototypeFallback() throws {
        let catalog = try GameDataLoader.decode(AssetCatalog.self, from: data("outputs/senki_gungi/game_design/ASSET_BINDINGS.json"))
        let resolver = AssetResolver(catalog: catalog)
        XCTAssertEqual(try resolver.resolve(characterId: "char_01", scene: .base, policy: .productionOnly).source, .production)
        let incomplete = catalog.characters.first { !$0.productionReady }
        if let id = incomplete?.characterId {
            XCTAssertEqual(try resolver.resolve(characterId: id, scene: .idle, policy: .allowPrototypeInDevelopment).source, .prototype)
            XCTAssertThrowsError(try resolver.resolve(characterId: id, scene: .idle, policy: .productionOnly))
        }
    }

    func testMatchFlowAndRematch() throws {
        var flow = MatchFlow(); try flow.begin(); try flow.selectOpponent("char_04"); try flow.selectDifficulty(.normal, ruleTier: .official, seed: 7); try flow.finish(.playerWin); try flow.rematch(seed: 8)
        XCTAssertEqual(flow.state, .match(opponentId: "char_04", difficulty: .normal, ruleTier: .official, seed: 8))
    }

    func testCompleteMatchFlowPreservesSelectionForEveryResult() throws {
        for result in [MatchResult.playerWin, .cpuWin, .draw] {
            var flow = MatchFlow()
            try flow.begin()
            try flow.selectOpponent("char_14")
            try flow.selectDifficulty(.hard, ruleTier: .advanced, seed: 41)
            try flow.finish(result)
            XCTAssertEqual(
                flow.state,
                .result(opponentId: "char_14", difficulty: .hard, ruleTier: .advanced, result: result)
            )
            try flow.rematch(seed: 42)
            XCTAssertEqual(
                flow.state,
                .match(opponentId: "char_14", difficulty: .hard, ruleTier: .advanced, seed: 42)
            )
            flow.returnToCharacterSelect()
            XCTAssertEqual(flow.state, .characterSelect)
        }
    }

    func testMatchFlowRejectsOutOfOrderActions() throws {
        var flow = MatchFlow()
        XCTAssertThrowsError(try flow.selectOpponent("char_01"))
        XCTAssertThrowsError(try flow.selectDifficulty(.normal, seed: 1))
        XCTAssertThrowsError(try flow.finish(.draw))
        XCTAssertThrowsError(try flow.rematch(seed: 2))
        try flow.begin()
        XCTAssertThrowsError(try flow.begin())
        XCTAssertThrowsError(try flow.selectDifficulty(.normal, seed: 3))
    }

    func testSaveV1RoundTripAndMigration() throws {
        let save = SaveDataV1(playerId: "test", now: Date(timeIntervalSince1970: 0))
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        let migrated = try SaveMigrator.migrate(encoder.encode(save))
        XCTAssertEqual(migrated, save)
    }

    func testLegacyProgressDefaultsToIntroTier() throws {
        let progress = ProgressRecord(unlockedOpponents: ["char_04"], clearedByDifficulty: [:], unlockedDifficulties: [.normal], lossStreakByOpponent: [:], unlockedRuleTiers: nil, graduationProgress: nil)
        XCTAssertEqual(progress.effectiveUnlockedRuleTiers, [.intro])
    }
}
