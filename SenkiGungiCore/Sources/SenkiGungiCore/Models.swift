import Foundation

public enum Faction: String, Codable, Sendable { case red, blue }
public enum Difficulty: String, Codable, CaseIterable, Sendable { case easy, normal, hard, master }
public enum SceneKey: String, Codable, CaseIterable, Sendable {
    case base, idle, select, happy, worried, attack, victory, defeat, skill, bond, awakening
}

public struct FairPlayPolicy: Codable, Equatable, Sendable {
    public let usesOnlyPublicBoardState: Bool
    public let readsPlayerInputBeforeCommit: Bool
    public let hiddenRngAdvantage: Bool
    public let extraMovesOrStats: Bool
    public let deterministicWithSeed: Bool

    public var violations: [String] {
        var result: [String] = []
        if !usesOnlyPublicBoardState { result.append("CPU must use only public board state") }
        if readsPlayerInputBeforeCommit { result.append("CPU cannot read uncommitted player input") }
        if hiddenRngAdvantage { result.append("CPU cannot receive hidden RNG advantage") }
        if extraMovesOrStats { result.append("CPU cannot receive extra moves or stats") }
        if !deterministicWithSeed { result.append("CPU must be reproducible with a seed") }
        return result
    }
}

public struct DifficultyProfile: Codable, Equatable, Sendable {
    public var depthDelta: Int?
    public var minDepth: Int?
    public var maxDepth: Int?
    public var mistakeRateAdd: Double?
    public var mistakeRateMultiplier: Double?
    public var mistakeRateMax: Double?
    public var choiceNoiseAdd: Int?
    public var choiceNoiseMultiplier: Double?
    public var adaptationMultiplier: Double?
    public var unlock: String
}

public struct EvaluationWeights: Codable, Equatable, Sendable {
    public let aggression, defense, center, material, development, risk: Int
}

public struct Opponent: Codable, Equatable, Sendable {
    public let order: Int
    public let id, cpuId, name, epithet: String
    public let faction: Faction
    public let archetype, strength, weakness: String
    public let searchDepth, thinkTimeMs: Int
    public let mistakeRate: Double
    public let choiceNoise, adaptation, openingMemoryPlies: Int
    public let weights: EvaluationWeights
}

public struct OpponentCatalog: Codable, Sendable {
    public let schemaVersion, matchFormat, designStatus: String
    public let fairPlay: FairPlayPolicy
    public let difficultyProfiles: [String: DifficultyProfile]
    public let opponents: [Opponent]

    public func validate() throws {
        guard matchFormat == "human_vs_single_cpu" else { throw DataError.unsupportedMatchFormat(matchFormat) }
        guard opponents.count == 14, Set(opponents.map(\.id)).count == 14 else { throw DataError.invalidOpponentCatalog }
        guard fairPlay.violations.isEmpty else { throw DataError.unfairCPU(fairPlay.violations) }
    }
}

public struct DialogueLines: Codable, Equatable, Sendable {
    public let encounter, select, win, lose, rematch: [String]
}
public struct CharacterDialogue: Codable, Equatable, Sendable {
    public let id, name, epithet: String
    public let faction: Faction
    public let lines: DialogueLines
}
public struct DialogueCatalog: Codable, Sendable {
    public let schemaVersion, status, contentRating, notes: String
    public let characters: [CharacterDialogue]
}

public struct TacticalDialogueLines: Codable, Equatable, Sendable {
    public let capture, threatened, check, promotion: [String]
}
public struct TacticalCharacterDialogue: Codable, Equatable, Sendable {
    public let id, name: String
    public let reactions: TacticalDialogueLines
}
public struct TacticalDialogueCatalog: Codable, Sendable {
    public let schemaVersion: Int
    public let status: String
    public let characters: [TacticalCharacterDialogue]
}

public struct AssetScene: Codable, Equatable, Sendable {
    public let productionPath: String
    public let productionReady: Bool
    public let prototypePath: String
    public let prototypeAvailable: Bool
    public let selectedSource, selectedPath: String
}
public struct CharacterAssets: Codable, Sendable {
    public let characterId, cpuId, displayName, epithet: String
    public let faction: Faction
    public let unlockOrder: Int
    public let productionReady: Bool
    public let scenes: [String: AssetScene]
}
public struct AssetCatalog: Codable, Sendable {
    public let schemaVersion, packageRoot: String
    public let characters: [CharacterAssets]
}

public enum DataError: Error, Equatable {
    case unsupportedMatchFormat(String), invalidOpponentCatalog, unfairCPU([String]), missingAsset(String, SceneKey)
}
