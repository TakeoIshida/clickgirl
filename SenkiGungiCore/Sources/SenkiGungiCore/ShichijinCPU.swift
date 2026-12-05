import Foundation

public struct ShichijinCPU: Sendable {
    private let engine = ShichijinRulesEngine()
    private let values: [PieceKind: Int] = [
        .sovereign: 10_000, .general: 500, .lancer: 300,
        .archer: 330, .scout: 120, .vanguard: 400
    ]

    public init() {}

    public func chooseMove(in state: ShichijinState, difficulty: Difficulty, opponent: Opponent) -> ShichijinMove? {
        let legal = engine.legalMoves(in: state)
        guard !legal.isEmpty else { return nil }

        let settings = searchSettings(difficulty: difficulty, opponent: opponent)
        let candidates = Array(ordered(legal).prefix(settings.width + 4))
        let ranked = candidates.map { move -> (ShichijinMove, Int) in
            guard let next = try? engine.applying(move, to: state) else { return (move, Int.min / 2) }
            let score = minimax(
                next, depth: settings.depth - 1, perspective: state.sideToMove,
                weights: opponent.weights, archetype: opponent.archetype,
                width: settings.width, alpha: Int.min / 2, beta: Int.max / 2
            )
            return (move, score + rootMoveBias(move, in: state, opponent: opponent))
        }.sorted { lhs, rhs in
            lhs.1 == rhs.1 ? lhs.0 < rhs.0 : lhs.1 > rhs.1
        }

        let roll = deterministicFraction(state: state, salt: opponent.order)
        if roll < settings.mistakeRate, ranked.count > 1 {
            let lowerBound = min(ranked.count - 1, max(1, ranked.count / 3))
            let span = ranked.count - lowerBound
            let index = lowerBound + Int(deterministicValue(state: state, salt: opponent.order + 97) % UInt64(span))
            return ranked[index].0
        }
        let choiceWindow = min(ranked.count, settings.choiceWindow)
        let index = Int(deterministicValue(state: state, salt: opponent.order + 211) % UInt64(choiceWindow))
        return ranked[index].0
    }

    private func searchSettings(difficulty: Difficulty, opponent: Opponent) -> (depth: Int, mistakeRate: Double, choiceWindow: Int, width: Int) {
        switch difficulty {
        case .easy: return (1, max(0.24, min(0.42, opponent.mistakeRate * 1.6)), 3, 4)
        case .normal: return (1, max(0.08, min(0.18, opponent.mistakeRate)), 2, 6)
        case .hard: return (2, min(0.04, opponent.mistakeRate * 0.35), 1, 5)
        case .master: return (2, 0, 1, 6)
        }
    }

    private func minimax(_ state: ShichijinState, depth: Int, perspective: ArmySide, weights: EvaluationWeights, archetype: String, width: Int, alpha: Int, beta: Int) -> Int {
        if depth <= 0 || state.outcome != nil { return evaluate(state, perspective: perspective, weights: weights, archetype: archetype) }
        let moves = engine.legalMoves(in: state)
        if moves.isEmpty { return evaluate(state, perspective: perspective, weights: weights, archetype: archetype) }
        let candidates = ordered(moves).prefix(width)

        var a = alpha, b = beta
        if state.sideToMove == perspective {
            var best = Int.min / 2
            for move in candidates {
                guard let next = try? engine.applying(move, to: state) else { continue }
                best = max(best, minimax(next, depth: depth - 1, perspective: perspective, weights: weights, archetype: archetype, width: width, alpha: a, beta: b))
                a = max(a, best)
                if b <= a { break }
            }
            return best
        } else {
            var best = Int.max / 2
            for move in candidates {
                guard let next = try? engine.applying(move, to: state) else { continue }
                best = min(best, minimax(next, depth: depth - 1, perspective: perspective, weights: weights, archetype: archetype, width: width, alpha: a, beta: b))
                b = min(b, best)
                if b <= a { break }
            }
            return best
        }
    }

    private func evaluate(_ state: ShichijinState, perspective: ArmySide, weights: EvaluationWeights, archetype: String) -> Int {
        if let outcome = state.outcome {
            switch outcome {
            case .checkmate(let loser), .timeout(let loser), .resigned(let loser): return loser == perspective ? -1_000_000 : 1_000_000
            case .adjudicated(let winner): return winner == perspective ? 800_000 : -800_000
            case .draw: return 0
            case .ongoing, .check: break
            }
        }
        let middle = (state.boardSize + 1) / 2
        func score(_ side: ArmySide) -> Int {
            state.pieces.filter { $0.side == side }.reduce(0) { total, piece in
                let material = (values[piece.kind] ?? 0) * weights.material
                let advance = (side == .red ? piece.square.rank - 1 : state.boardSize - piece.square.rank) * weights.development * 4
                let center = max(0, state.boardSize - abs(piece.square.file - middle) - abs(piece.square.rank - middle)) * weights.center * 2
                return total + material + advance + center
            }
        }
        let own = score(perspective), enemy = score(perspective.opponent)
        let enemyAttacks = engine.attackedSquares(in: state, by: perspective.opponent)
        let ownAttacks = engine.attackedSquares(in: state, by: perspective)
        let threatened = state.pieces.filter { $0.side == perspective && enemyAttacks.contains($0.square) }
            .reduce(0) { $0 + (values[$1.kind] ?? 0) }
        let safety = -threatened * max(0, 100 - weights.risk) / 10
        let activity = ownAttacks.count * weights.risk * 3
        let ownKing = state.pieces.first { $0.side == perspective && $0.kind == .sovereign }?.square
        let enemyKing = state.pieces.first { $0.side == perspective.opponent && $0.kind == .sovereign }?.square
        let defense = ownKing.map { engine.attackedSquares(in: state, by: perspective.opponent).contains($0) ? -weights.defense * 120 : weights.defense * 15 } ?? -500_000
        let aggression = enemyKing.map { engine.attackedSquares(in: state, by: perspective).contains($0) ? weights.aggression * 100 : 0 } ?? 500_000
        let style = styleBonus(state, side: perspective, archetype: archetype, ownAttacks: ownAttacks)
        return own - enemy + defense + aggression + safety + activity + style
    }

    private func styleBonus(_ state: ShichijinState, side: ArmySide, archetype: String, ownAttacks: Set<Square>) -> Int {
        let pieces = state.pieces.filter { $0.side == side }
        let middle = (state.boardSize + 1) / 2
        let advance = pieces.reduce(0) { $0 + (side == .red ? $1.square.rank - 1 : state.boardSize - $1.square.rank) }
        let edge = pieces.filter { $0.square.file == 1 || $0.square.file == state.boardSize }.count
        let center = pieces.filter { abs($0.square.file - middle) <= 1 && abs($0.square.rank - middle) <= 1 }.count
        switch archetype {
        case "tutorial_aggressor", "rush": return advance * 70
        case "flanker": return edge * 180 + advance * 30
        case "zoning", "long_plan": return ownAttacks.count * 45
        case "counter", "precision_counter", "fortress": return -advance * 20 + center * 45
        case "center_control": return center * 220
        case "trickster": return ownAttacks.count * 30 + edge * 100
        case "adaptive", "balanced_connector", "commander", "final_all_rounder": return center * 100 + advance * 25
        default: return 0
        }
    }

    private func ordered(_ moves: [ShichijinMove]) -> [ShichijinMove] {
        moves.sorted {
            let left = ($0.capture.flatMap { values[$0] } ?? 0) + ($0.promotion ? 400 : 0)
            let right = ($1.capture.flatMap { values[$0] } ?? 0) + ($1.promotion ? 400 : 0)
            return left == right ? $0 < $1 : left > right
        }
    }

    private func rootMoveBias(_ move: ShichijinMove, in state: ShichijinState, opponent: Opponent) -> Int {
        guard let piece = state.piece(at: move.from) else { return 0 }
        let middle = (state.boardSize + 1) / 2
        let forwardDelta = piece.side == .red ? move.to.rank - move.from.rank : move.from.rank - move.to.rank
        let edgeDistance = abs(move.to.file - middle)
        let centerDistance = abs(move.to.file - middle) + abs(move.to.rank - middle)
        let wasThreatened = engine.attackedSquares(in: state, by: piece.side.opponent).contains(move.from)
        let capture = move.capture.flatMap { values[$0] } ?? 0
        var bias: Int
        switch opponent.archetype {
        case "tutorial_aggressor": bias = forwardDelta * 420 + capture * 2
        case "flanker": bias = edgeDistance * 520 + forwardDelta * 120
        case "rush": bias = forwardDelta * 760 + capture * 2
        case "zoning": bias = (piece.kind == .archer || piece.kind == .lancer ? 900 : 0) - centerDistance * 40
        case "balanced_connector": bias = -centerDistance * 180 + capture
        case "counter": bias = (wasThreatened ? 1_200 : 0) + capture * 2 - forwardDelta * 80
        case "center_control": bias = -centerDistance * 420
        case "precision_counter": bias = (wasThreatened ? 1_400 : 0) + capture * 3 - centerDistance * 80
        case "trickster": bias = edgeDistance * 260 + forwardDelta * 180 + (move.capture == nil ? 300 : 0)
        case "adaptive": bias = capture * 2 - centerDistance * 170 + (wasThreatened ? 600 : 0)
        case "fortress": bias = (piece.side == .blue ? move.to.rank : state.boardSize + 1 - move.to.rank) * 150 + (wasThreatened ? 900 : 0)
        case "long_plan": bias = (piece.kind == .archer ? 1_000 : 0) - centerDistance * 100
        case "commander": bias = (piece.kind == .general ? 1_050 : 0) + capture * 2 - centerDistance * 160
        case "final_all_rounder": bias = capture * 3 - centerDistance * 230 + forwardDelta * 120
        default: bias = 0
        }
        return bias + personaVariation(move, opponent: opponent)
    }

    private func personaVariation(_ move: ShichijinMove, opponent: Opponent) -> Int {
        var hash: UInt64 = 1_469_598_103_934_665_603
        for byte in "\(opponent.cpuId)|\(move.from.notation)|\(move.to.notation)".utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        let range = max(1, opponent.choiceNoise * 35)
        return Int(hash % UInt64(range))
    }

    private func deterministicFraction(state: ShichijinState, salt: Int) -> Double {
        Double(deterministicValue(state: state, salt: salt) % 10_000) / 10_000
    }

    private func deterministicValue(state: ShichijinState, salt: Int) -> UInt64 {
        var hash = state.seed ^ UInt64(state.plyCount &* 1_009) ^ UInt64(max(0, salt) &* 65_537)
        for byte in engine.positionKey(state).utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return hash
    }
}
