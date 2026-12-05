import Foundation

public protocol MatchRulesEngine: Sendable {
    associatedtype Position: Codable & Sendable
    associatedtype Move: Codable & Sendable
    /// Rule content is injected by the app. `official` is the only full-rules tier;
    /// this core deliberately does not invent board or piece behavior.
    func initialPosition(seed: UInt64, ruleTier: RuleTier) throws -> Position
    func legalMoves(in position: Position) -> [Move]
    func applying(_ move: Move, to position: Position) throws -> Position
    func result(of position: Position) -> MatchResult?
}

public enum RuleTier: String, Codable, CaseIterable, Sendable {
    case intro, basic, advanced, official
}

public enum MatchResult: String, Codable, Sendable { case playerWin, cpuWin, draw }
public enum MatchFlowState: Equatable, Sendable {
    case title
    case characterSelect
    case difficultySelect(opponentId: String)
    case match(opponentId: String, difficulty: Difficulty, ruleTier: RuleTier, seed: UInt64)
    case result(opponentId: String, difficulty: Difficulty, ruleTier: RuleTier, result: MatchResult)
}

public enum MatchFlowError: Error, Equatable { case invalidTransition }

public struct MatchFlow: Sendable {
    public private(set) var state: MatchFlowState = .title
    public init() {}
    public mutating func begin() throws { guard state == .title else { throw MatchFlowError.invalidTransition }; state = .characterSelect }
    public mutating func selectOpponent(_ id: String) throws { guard state == .characterSelect else { throw MatchFlowError.invalidTransition }; state = .difficultySelect(opponentId: id) }
    public mutating func selectDifficulty(_ difficulty: Difficulty, ruleTier: RuleTier = .official, seed: UInt64) throws {
        guard case let .difficultySelect(id) = state else { throw MatchFlowError.invalidTransition }
        state = .match(opponentId: id, difficulty: difficulty, ruleTier: ruleTier, seed: seed)
    }
    public mutating func finish(_ result: MatchResult) throws {
        guard case let .match(id, difficulty, tier, _) = state else { throw MatchFlowError.invalidTransition }
        state = .result(opponentId: id, difficulty: difficulty, ruleTier: tier, result: result)
    }
    public mutating func rematch(seed: UInt64) throws {
        guard case let .result(id, difficulty, tier, _) = state else { throw MatchFlowError.invalidTransition }
        state = .match(opponentId: id, difficulty: difficulty, ruleTier: tier, seed: seed)
    }
    public mutating func returnToCharacterSelect() { state = .characterSelect }
}
