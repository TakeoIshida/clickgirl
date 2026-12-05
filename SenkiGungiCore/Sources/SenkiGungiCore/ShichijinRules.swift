import Foundation

public struct ShichijinRulesDraft: Codable, Sendable {
    public struct ProgressiveRules: Codable, Sendable {
        public struct Tier: Codable, Sendable { public let id: RuleTier; public let opponents: [String] }
        public let tiersRemainReplayable: Bool
        public let tiers: [Tier]
    }
    public let schemaVersion: Int
    public let status, ruleSetId, displayName: String
    public let progressiveRules: ProgressiveRules

    public func validateForEngine() throws {
        guard status == "draft_unapproved", ruleSetId == "senki_gungi_shichijin_v0_1",
              Set(progressiveRules.tiers.map(\.id)) == Set(RuleTier.allCases) else { throw ShichijinRuleError.incompatibleDraft }
    }
}

/// Executable implementation of the unapproved "七陣戦 v0.1" draft.
/// Keep this type replaceable until the product rules are approved.
public struct ShichijinRulesEngine: MatchRulesEngine {
    public typealias Position = ShichijinState
    public typealias Move = ShichijinMove

    public let ruleSetID = "senki_gungi_shichijin_v0_1"
    public let draftStatus = "draft_unapproved"
    public init() {}

    public func initialPosition(seed: UInt64, ruleTier: RuleTier) throws -> ShichijinState {
        var pieces: [ShichijinPiece] = []
        func add(_ side: ArmySide, _ kind: PieceKind, _ names: [String]) {
            pieces += names.compactMap { Square(notation: $0).map { ShichijinPiece(side: side, kind: kind, square: $0) } }
        }
        if ruleTier == .intro {
            add(.red, .sovereign, ["C1"]); add(.red, .general, ["C2"]); add(.red, .lancer, ["A1", "E1"])
            add(.blue, .sovereign, ["C5"]); add(.blue, .general, ["C4"]); add(.blue, .lancer, ["A5", "E5"])
        } else {
            add(.red, .sovereign, ["D1"]); add(.red, .general, ["D2"]); add(.red, .lancer, ["B1", "F1"]); add(.red, .archer, ["C2", "E2"])
            add(.blue, .sovereign, ["D7"]); add(.blue, .general, ["D6"]); add(.blue, .lancer, ["B7", "F7"]); add(.blue, .archer, ["C6", "E6"])
            if ruleTier == .advanced || ruleTier == .official {
                add(.red, .scout, ["B2", "F2"]); add(.blue, .scout, ["B6", "F6"])
            }
        }
        var state = ShichijinState(ruleTier: ruleTier, sideToMove: .red, pieces: pieces, seed: seed)
        state.repetitionCounts[positionKey(state)] = 1
        return state
    }

    public func legalMoves(in position: ShichijinState) -> [ShichijinMove] {
        guard position.outcome == nil else { return [] }
        return pseudoMoves(in: position, for: position.sideToMove).filter { move in
            guard let next = try? applyingUnchecked(move, to: position, adjudicate: false) else { return false }
            return !isInCheck(position.sideToMove, in: next)
        }.sorted()
    }

    public func applying(_ move: ShichijinMove, to position: ShichijinState) throws -> ShichijinState {
        guard legalMoves(in: position).contains(move) else { throw ShichijinRuleError.illegalMove }
        return try applyingUnchecked(move, to: position, adjudicate: true)
    }

    public func result(of position: ShichijinState) -> MatchResult? {
        switch status(of: position) {
        case .checkmate(let loser): return loser == .red ? .cpuWin : .playerWin
        case .adjudicated(let winner): return winner == .red ? .playerWin : .cpuWin
        case .draw: return .draw
        case .timeout(let loser), .resigned(let loser): return loser == .red ? .cpuWin : .playerWin
        case .ongoing, .check: return nil
        }
    }

    public func status(of state: ShichijinState) -> ShichijinStatus {
        if let outcome = state.outcome { return outcome }
        let moves = legalMoves(in: state)
        if moves.isEmpty { return isInCheck(state.sideToMove, in: state) ? .checkmate(loser: state.sideToMove) : .draw(.stalemate) }
        return isInCheck(state.sideToMove, in: state) ? .check(state.sideToMove) : .ongoing
    }

    public func attackedSquares(in state: ShichijinState, by side: ArmySide) -> Set<Square> {
        var result = Set<Square>()
        for piece in state.pieces where piece.side == side {
            for square in attacks(from: piece, in: state) { result.insert(square) }
        }
        return result
    }

    public func positionKey(_ state: ShichijinState) -> String {
        let board = state.pieces.sorted { $0.square < $1.square }.map { "\($0.side.rawValue):\($0.kind.rawValue):\($0.square.notation)" }.joined(separator: ",")
        return "\(state.ruleTier.rawValue)|\(state.sideToMove.rawValue)|\(board)"
    }

    public func adjudicatingClock(_ state: ShichijinState) -> ShichijinState {
        var copy = state
        if copy.clocks.milliseconds(for: copy.sideToMove) <= 0 { copy.outcome = .timeout(loser: copy.sideToMove) }
        return copy
    }

    private func applyingUnchecked(_ move: ShichijinMove, to state: ShichijinState, adjudicate: Bool) throws -> ShichijinState {
        var next = state
        guard next.pieces.contains(where: { $0.square == move.from && $0.side == state.sideToMove }) else { throw ShichijinRuleError.noPiece }
        let captured = next.pieces.first(where: { $0.square == move.to })
        next.pieces.removeAll { $0.square == move.to }
        guard let index = next.pieces.firstIndex(where: { $0.square == move.from && $0.side == state.sideToMove }) else { throw ShichijinRuleError.noPiece }
        next.pieces[index].square = move.to
        var promoted = false
        if (state.ruleTier == .advanced || state.ruleTier == .official), next.pieces[index].kind == .scout,
           (next.pieces[index].side == .red ? move.to.rank == next.boardSize : move.to.rank == 1) {
            next.pieces[index].kind = .vanguard; promoted = true
        }
        next.noProgressPly = (captured != nil || promoted) ? 0 : state.noProgressPly + 1
        next.plyCount += 1
        next.sideToMove = state.sideToMove.opponent
        if let captured, captured.kind == .sovereign {
            next.outcome = .checkmate(loser: captured.side)
            return next
        }
        let key = positionKey(next); next.repetitionCounts[key, default: 0] += 1
        if adjudicate {
            if repetitionEnabled(next.ruleTier), next.repetitionCounts[key, default: 0] >= 3 { next.outcome = pointsOutcome(in: next, tiedDraw: .threefoldRepetition) }
            else if let limit = noProgressLimit(next.ruleTier), next.noProgressPly >= limit { next.outcome = pointsOutcome(in: next, tiedDraw: .noProgress) }
            else if next.plyCount >= plyLimit(next.ruleTier) {
                next.outcome = pointsOutcome(in: next, tiedDraw: .safetyLimit)
            }
            else {
                let replies = legalMoves(in: next)
                if replies.isEmpty { next.outcome = isInCheck(next.sideToMove, in: next) ? .checkmate(loser: next.sideToMove) : .draw(.stalemate) }
            }
        }
        return next
    }

    private func pseudoMoves(in state: ShichijinState, for side: ArmySide) -> [ShichijinMove] {
        state.pieces.filter { $0.side == side }.flatMap { piece in
            destinations(for: piece, in: state).compactMap { target in
                if let occupant = state.piece(at: target), occupant.side == side { return nil }
                return ShichijinMove(from: piece.square, to: target, promotion: piece.kind == .scout && (target.rank == 1 || target.rank == state.boardSize), capture: state.piece(at: target)?.kind)
            }
        }
    }

    private func destinations(for piece: ShichijinPiece, in state: ShichijinState) -> [Square] {
        let forward = piece.side == .red ? 1 : -1
        switch piece.kind {
        case .sovereign, .vanguard: return step(piece.square, vectors: kingVectors, max: 1, state: state)
        case .general: return step(piece.square, vectors: orthogonal, max: 2, state: state)
        case .archer: return step(piece.square, vectors: diagonal, max: 2, state: state)
        case .lancer:
            return step(piece.square, vectors: orthogonal, max: 1, state: state) + step(piece.square, vectors: [(0, forward)], max: 2, state: state).filter { abs($0.rank - piece.square.rank) == 2 }
        case .scout:
            let quiet = [(0, forward), (-1, 0), (1, 0)].compactMap { piece.square.offset(file: $0.0, rank: $0.1, boardSize: state.boardSize) }.filter { state.piece(at: $0) == nil }
            let captures = [(-1, forward), (1, forward)].compactMap { piece.square.offset(file: $0.0, rank: $0.1, boardSize: state.boardSize) }.filter { state.piece(at: $0)?.side == piece.side.opponent }
            return quiet + captures
        }
    }

    private func attacks(from piece: ShichijinPiece, in state: ShichijinState) -> [Square] {
        if piece.kind == .scout {
            let f = piece.side == .red ? 1 : -1
            return [(-1, f), (1, f)].compactMap { piece.square.offset(file: $0.0, rank: $0.1, boardSize: state.boardSize) }
        }
        return destinations(for: piece, in: state)
    }

    private func step(_ origin: Square, vectors: [(Int, Int)], max: Int, state: ShichijinState) -> [Square] {
        var result: [Square] = []
        for vector in vectors {
            for distance in 1...max {
                guard let square = origin.offset(file: vector.0 * distance, rank: vector.1 * distance, boardSize: state.boardSize) else { break }
                result.append(square)
                if state.piece(at: square) != nil { break }
            }
        }
        return result
    }

    private func isInCheck(_ side: ArmySide, in state: ShichijinState) -> Bool {
        guard let king = state.pieces.first(where: { $0.side == side && $0.kind == .sovereign })?.square else { return true }
        return attackedSquares(in: state, by: side.opponent).contains(king)
    }
    private func repetitionEnabled(_ tier: RuleTier) -> Bool { tier == .advanced || tier == .official }
    private func noProgressLimit(_ tier: RuleTier) -> Int? { tier == .basic ? 40 : (tier == .advanced || tier == .official ? 60 : nil) }
    private func plyLimit(_ tier: RuleTier) -> Int {
        switch tier { case .intro: 60; case .basic: 80; case .advanced: 100; case .official: 120 }
    }
    private func materialScore(_ side: ArmySide, in state: ShichijinState) -> Int {
        let values: [PieceKind:Int] = [.sovereign: 10_000, .general: 500, .lancer: 300, .archer: 330, .scout: 120, .vanguard: 400]
        let middle = (state.boardSize + 1) / 2
        return state.pieces.filter { $0.side == side }.reduce(0) { total, piece in
            let advance = side == .red ? piece.square.rank - 1 : state.boardSize - piece.square.rank
            let center = state.boardSize - abs(piece.square.file - middle) - abs(piece.square.rank - middle)
            return total + (values[piece.kind] ?? 0) + advance * 5 + max(0, center) * 2
        }
    }
    private func pointsOutcome(in state: ShichijinState, tiedDraw: DrawReason) -> ShichijinStatus {
        let red = materialScore(.red, in: state), blue = materialScore(.blue, in: state)
        return red == blue ? .draw(tiedDraw) : .adjudicated(winner: red > blue ? .red : .blue)
    }
    private let orthogonal = [(0,-1),(-1,0),(1,0),(0,1)]
    private let diagonal = [(-1,-1),(1,-1),(-1,1),(1,1)]
    private var kingVectors: [(Int, Int)] { orthogonal + diagonal }
}

public enum ArmySide: String, Codable, Sendable { case red, blue; public var opponent: Self { self == .red ? .blue : .red } }
public enum PieceKind: String, Codable, Hashable, Sendable { case sovereign = "K", general = "G", lancer = "L", archer = "A", scout = "S", vanguard = "V" }

public struct Square: Codable, Hashable, Comparable, Sendable {
    public let file, rank: Int
    public init(file: Int, rank: Int) { self.file = file; self.rank = rank }
    public init?(notation: String) {
        guard notation.count >= 2, let scalar = notation.unicodeScalars.first, let rank = Int(notation.dropFirst()) else { return nil }
        self.file = Int(scalar.value) - 64; self.rank = rank
    }
    public var notation: String { "\(Character(UnicodeScalar(file + 64)!))\(rank)" }
    public func offset(file df: Int, rank dr: Int, boardSize: Int) -> Square? {
        let target = Square(file: file + df, rank: rank + dr)
        return (1...boardSize).contains(target.file) && (1...boardSize).contains(target.rank) ? target : nil
    }
    public static func < (lhs: Square, rhs: Square) -> Bool { lhs.file == rhs.file ? lhs.rank < rhs.rank : lhs.file < rhs.file }
}

public struct ShichijinPiece: Codable, Equatable, Sendable {
    public let side: ArmySide
    public var kind: PieceKind
    public var square: Square
    public init(side: ArmySide, kind: PieceKind, square: Square) { self.side = side; self.kind = kind; self.square = square }
}
public struct ShichijinMove: Codable, Hashable, Comparable, Sendable {
    public let from, to: Square
    public let promotion: Bool
    public let capture: PieceKind?
    public init(from: Square, to: Square, promotion: Bool = false, capture: PieceKind? = nil) { self.from = from; self.to = to; self.promotion = promotion; self.capture = capture }
    public static func < (l: Self, r: Self) -> Bool {
        let lk = "\(l.from.notation)|\(l.to.notation)|\(l.promotion ? 1 : 0)|\(l.capture?.rawValue ?? "")"
        let rk = "\(r.from.notation)|\(r.to.notation)|\(r.promotion ? 1 : 0)|\(r.capture?.rawValue ?? "")"
        return lk < rk
    }
}
public struct ClockState: Codable, Equatable, Sendable {
    public var redMilliseconds, blueMilliseconds: Int
    public func milliseconds(for side: ArmySide) -> Int { side == .red ? redMilliseconds : blueMilliseconds }
}
public struct ShichijinState: Codable, Equatable, Sendable {
    public let ruleTier: RuleTier
    public var sideToMove: ArmySide
    public var pieces: [ShichijinPiece]
    public var seed: UInt64
    public var plyCount = 0, noProgressPly = 0
    public var repetitionCounts: [String: Int] = [:]
    public var clocks: ClockState
    public var outcome: ShichijinStatus?
    public var boardSize: Int { ruleTier == .intro ? 5 : 7 }
    public init(ruleTier: RuleTier, sideToMove: ArmySide, pieces: [ShichijinPiece], seed: UInt64, clocks: ClockState? = nil) {
        self.ruleTier = ruleTier; self.sideToMove = sideToMove; self.pieces = pieces; self.seed = seed
        let initial = ruleTier == .basic ? 600_000 : (ruleTier == .advanced ? 420_000 : 300_000)
        self.clocks = clocks ?? .init(redMilliseconds: initial, blueMilliseconds: initial)
    }
    public func piece(at square: Square) -> ShichijinPiece? { pieces.first { $0.square == square } }
}
public enum DrawReason: String, Codable, Sendable { case stalemate, threefoldRepetition, noProgress, safetyLimit }
public enum ShichijinStatus: Codable, Equatable, Sendable {
    case ongoing, check(ArmySide), checkmate(loser: ArmySide), adjudicated(winner: ArmySide), draw(DrawReason), timeout(loser: ArmySide), resigned(loser: ArmySide)
}
public enum ShichijinRuleError: Error, Equatable { case illegalMove, noPiece, cannotCaptureSovereign, incompatibleDraft }
