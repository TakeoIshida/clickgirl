import Foundation

public struct PlayerRecord: Codable, Equatable, Sendable { public var playerId: String; public var createdAt, updatedAt: Date }
public struct ProgressRecord: Codable, Equatable, Sendable {
    public var unlockedOpponents: [String]
    public var clearedByDifficulty: [String: [String]]
    public var unlockedDifficulties: [Difficulty]
    public var lossStreakByOpponent: [String: Int]
    /// Optional for backward compatibility with saves created before staged rules.
    public var unlockedRuleTiers: [RuleTier]?
    public var graduationProgress: [String: Int]?

    public var effectiveUnlockedRuleTiers: [RuleTier] { unlockedRuleTiers ?? [.intro] }
}
public enum AnimationSpeed: String, Codable, Sendable { case slow, normal, fast }
public struct SettingsRecord: Codable, Equatable, Sendable {
    public var musicVolume, sfxVolume: Double
    public var animationSpeed: AnimationSpeed
    public var confirmMove, showHints: Bool
}
public struct StatsRecord: Codable, Equatable, Sendable {
    public var matches, wins, losses: Int
    public var lastOpponentId: String?
    public var lastDifficulty: Difficulty?
}
public struct SaveDataV1: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public var player: PlayerRecord
    public var progress: ProgressRecord
    public var settings: SettingsRecord
    public var stats: StatsRecord
    public init(playerId: String = "local_player", now: Date = Date()) {
        schemaVersion = 1
        player = .init(playerId: playerId, createdAt: now, updatedAt: now)
        progress = .init(unlockedOpponents: ["char_04"], clearedByDifficulty: Dictionary(uniqueKeysWithValues: Difficulty.allCases.map { ($0.rawValue, []) }), unlockedDifficulties: [.normal], lossStreakByOpponent: [:], unlockedRuleTiers: [.intro], graduationProgress: [:])
        settings = .init(musicVolume: 0.8, sfxVolume: 0.8, animationSpeed: .normal, confirmMove: true, showHints: true)
        stats = .init(matches: 0, wins: 0, losses: 0, lastOpponentId: nil, lastDifficulty: nil)
    }
}

public enum SaveMigrator {
    public static func migrate(_ data: Data) throws -> SaveDataV1 {
        let probe = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard (probe?["schemaVersion"] as? Int) == 1 else { throw CocoaError(.coderInvalidValue) }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(SaveDataV1.self, from: data)
    }
}
