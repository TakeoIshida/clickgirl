import Foundation
import SwiftUI

@MainActor
final class GameViewModel: ObservableObject {
    enum Screen { case title, tutorial, select, setup, match, result, playtest }
    struct PlaytestRecord: Codable, Identifiable {
        let id: UUID
        let playedAt: Date
        let opponentID: String
        let opponentName: String
        let difficulty: Difficulty
        let tier: RuleTier
        let result: String
        let plyCount: Int
        let durationSeconds: Int
    }
    @Published var screen: Screen = .title
    @Published var opponents: [Opponent] = []
    @Published var selectedOpponent: Opponent?
    @Published var difficulty: Difficulty = .normal
    @Published var tier: RuleTier = .intro
    @Published var state: ShichijinState?
    @Published var selectedSquare: Square?
    @Published var resultText = ""
    @Published var cpuThinking = false
    @Published var unlockedTierIndex: Int = UserDefaults.standard.integer(forKey: "unlockedRuleTier")
    @Published var unlockedOpponentCount: Int = max(1, UserDefaults.standard.integer(forKey: "unlockedOpponentCount"))
    @Published var newlyUnlockedTier: RuleTier?
    @Published var newlyUnlockedOpponent: Opponent?
    @Published var playtestRecords: [PlaytestRecord] = []
    @Published var currentDialogue = ""
    @Published var currentScene: SceneKey = .idle
    @Published var tutorialStep: Int = UserDefaults.standard.integer(forKey: "firstPlayTutorialStep")
    @Published var tutorialMessage = "紅軍の駒を選んでね"
    @Published var tutorialCPUThinking = false
    @Published var hasCompletedFirstPlayTutorial = UserDefaults.standard.bool(forKey: "hasCompletedFirstPlayTutorialV1")
    private var dialogueByID: [String: CharacterDialogue] = [:]
    private var tacticalDialogueByID: [String: TacticalCharacterDialogue] = [:]
    private let engine = ShichijinRulesEngine()
    private let playtestKey = "senkiGungiPlaytestRecordsV1"
    private let unlockedOpponentKey = "unlockedOpponentCount"
    private let tutorialCompletedKey = "hasCompletedFirstPlayTutorialV1"
    private let tutorialStepKey = "firstPlayTutorialStep"
    private var matchStartedAt: Date?
    private var didRecordCurrentMatch = false

    init() { loadCatalog(); loadDialogue(); loadTacticalDialogue(); loadPlaytestRecords() }

    func loadCatalog() {
        guard let url = Bundle.main.url(forResource: "CPU_OPPONENTS", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(OpponentCatalog.self, from: data) else { return }
        opponents = catalog.opponents.sorted { $0.order < $1.order }
        unlockedOpponentCount = min(max(1, unlockedOpponentCount), opponents.count)
    }

    func loadDialogue() {
        guard let url = Bundle.main.url(forResource: "CHARACTER_DIALOGUE", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(DialogueCatalog.self, from: data) else { return }
        dialogueByID = Dictionary(uniqueKeysWithValues: catalog.characters.map { ($0.id, $0) })
    }

    func loadTacticalDialogue() {
        guard let url = Bundle.main.url(forResource: "TACTICAL_DIALOGUE", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(TacticalDialogueCatalog.self, from: data) else { return }
        tacticalDialogueByID = Dictionary(uniqueKeysWithValues: catalog.characters.map { ($0.id, $0) })
    }

    func begin() {
        if hasCompletedFirstPlayTutorial {
            screen = .select
        } else {
            startFirstPlayTutorial()
        }
    }

    func startFirstPlayTutorial() {
        guard let mio = opponents.first(where: { $0.order == 1 }) else { return }
        selectedOpponent = mio
        tier = .intro
        difficulty = .easy
        tutorialStep = min(max(tutorialStep, 0), 4)
        tutorialMessage = tutorialStep == 3 ? "紅軍の駒を選んでね" : ""
        if tutorialStep >= 3 {
            state = try? engine.initialPosition(seed: 1, ruleTier: .intro)
        }
        selectedSquare = nil
        screen = .tutorial
    }

    func advanceTutorial() {
        guard tutorialStep < 3 else { return }
        tutorialStep += 1
        UserDefaults.standard.set(tutorialStep, forKey: tutorialStepKey)
        if tutorialStep == 3 {
            state = try? engine.initialPosition(seed: 1, ruleTier: .intro)
            selectedSquare = nil
            tutorialMessage = "紅軍の駒を選んでね"
        }
    }

    func tapTutorial(_ square: Square) {
        guard tutorialStep == 3, !tutorialCPUThinking, var position = state, position.sideToMove == .red else { return }
        if let from = selectedSquare {
            if let move = engine.legalMoves(in: position).first(where: { $0.from == from && $0.to == square }),
               let next = try? engine.applying(move, to: position) {
                position = next
                state = position
                selectedSquare = nil
                tutorialMessage = "いい手だよ。次はミオの番"
                tutorialCPUThinking = true
                Task {
                    try? await Task.sleep(for: .milliseconds(500))
                    if var replyPosition = state,
                       let reply = engine.legalMoves(in: replyPosition).first,
                       let replied = try? engine.applying(reply, to: replyPosition) {
                        replyPosition = replied
                        state = replyPosition
                    }
                    tutorialCPUThinking = false
                    tutorialStep = 4
                    tutorialMessage = "一手ずつ交互に動かす流れを覚えたよ"
                    UserDefaults.standard.set(tutorialStep, forKey: tutorialStepKey)
                    AccessibilityNotification.Announcement("操作練習完了").post()
                }
            } else {
                selectedSquare = position.piece(at: square)?.side == .red ? square : nil
                tutorialMessage = selectedSquare == nil ? "紅軍の駒を選んでね" : "黄色く示されたマスへ動かしてね"
            }
        } else if position.piece(at: square)?.side == .red {
            selectedSquare = square
            tutorialMessage = "黄色く示されたマスへ動かしてね"
        } else {
            tutorialMessage = "まず紅軍の駒を選んでね"
        }
    }

    func completeFirstPlayTutorial() {
        guard tutorialStep == 4 else { return }
        hasCompletedFirstPlayTutorial = true
        UserDefaults.standard.set(true, forKey: tutorialCompletedKey)
        UserDefaults.standard.removeObject(forKey: tutorialStepKey)
        tutorialStep = 0
        state = nil
        selectedSquare = nil
        screen = .select
    }
    func showPlaytest() { screen = .playtest }
    func backToTitle() { screen = .title }
    func choose(_ opponent: Opponent) {
        guard isOpponentUnlocked(opponent) else { return }
        selectedOpponent = opponent
        currentScene = .select
        currentDialogue = line(for: opponent, category: .select, salt: 0)
        screen = .setup
    }
    @Published private(set) var review: (id: UUID, board: ShichijinState, move: ShichijinMove)?
    func start(isRematch: Bool = false) {
        review = nil
        guard tierIndex(tier) <= unlockedTierIndex else { return }
        state = try? engine.initialPosition(seed: UInt64.random(in: 1...UInt64.max), ruleTier: tier)
        selectedSquare = nil; resultText = ""; newlyUnlockedTier = nil; newlyUnlockedOpponent = nil
        currentScene = isRematch ? .bond : .idle
        if let opponent = selectedOpponent {
            currentDialogue = line(for: opponent, category: isRematch ? .rematch : .encounter, salt: 0)
        }
        matchStartedAt = Date(); didRecordCurrentMatch = false; screen = .match
    }
    func tap(_ square: Square) {
        guard !cpuThinking, var position = state, position.sideToMove == .red else { return }
        if let from = selectedSquare {
            if let move = engine.legalMoves(in: position).first(where: { $0.from == from && $0.to == square }),
               let next = try? engine.applying(move, to: position) {
                review = (UUID(), position, move)
                position = next; state = position; selectedSquare = nil
                reactToPlayerMove(move, state: position)
                checkResult()
                if screen == .match { cpuMove() }
            } else { selectedSquare = position.piece(at: square)?.side == .red ? square : nil }
        } else if position.piece(at: square)?.side == .red { selectedSquare = square }
    }
    func cpuMove() {
        guard let position = state, position.sideToMove == .blue else { return }
        cpuThinking = true
        AccessibilityNotification.Announcement("CPU思考中").post()
        let selectedDifficulty = difficulty
        let opponent = selectedOpponent
        Task {
            try? await Task.sleep(for: .milliseconds(min(selectedOpponent?.thinkTimeMs ?? 350, 700)))
            guard var current = state, let opponent else { cpuThinking = false; return }
            let move = await Task.detached(priority: .userInitiated) {
                ShichijinCPU().chooseMove(in: position, difficulty: selectedDifficulty, opponent: opponent)
            }.value
            if let move, let next = try? engine.applying(move, to: current) {
                current = next; state = current
                reactToCPUMove(move, state: current)
            }
            cpuThinking = false; checkResult()
            if screen == .match { AccessibilityNotification.Announcement("あなたの手番").post() }
        }
    }
    private func checkResult() {
        guard let state, let result = engine.result(of: state) else { return }
        resultText = result == .playerWin ? "勝利" : result == .cpuWin ? "敗北" : "引き分け"
        if let opponent = selectedOpponent {
            currentScene = result == .playerWin ? .defeat : result == .cpuWin ? .victory : .worried
            let category: DialogueCategory = result == .playerWin ? .lose : result == .cpuWin ? .win : .rematch
            currentDialogue = line(for: opponent, category: category, salt: state.plyCount)
        }
        if result == .playerWin, tierIndex(tier) == unlockedTierIndex, unlockedTierIndex < RuleTier.allCases.count - 1 {
            unlockedTierIndex += 1
            UserDefaults.standard.set(unlockedTierIndex, forKey: "unlockedRuleTier")
            newlyUnlockedTier = RuleTier.allCases[unlockedTierIndex]
        }
        if result == .playerWin, let opponent = selectedOpponent {
            unlockNextOpponentIfNeeded(after: opponent)
        }
        recordPlaytest(result: resultText)
        AccessibilityNotification.Announcement(resultText).post()
        screen = .result
    }
    func resign() {
        resultText = "投了"
        if let opponent = selectedOpponent {
            currentScene = .victory
            currentDialogue = line(for: opponent, category: .win, salt: state?.plyCount ?? 0)
        }
        recordPlaytest(result: resultText); screen = .result
        AccessibilityNotification.Announcement("投了").post()
    }
    func rematch() { start(isRematch: true) }
    func backToSelect() { screen = .select; state = nil }
    func isUnlocked(_ candidate: RuleTier) -> Bool { tierIndex(candidate) <= unlockedTierIndex }
    func isOpponentUnlocked(_ opponent: Opponent) -> Bool {
        guard let index = opponents.firstIndex(where: { $0.id == opponent.id }) else { return false }
        return index < unlockedOpponentCount
    }
    func legalTargets() -> Set<Square> {
        guard let state, let selectedSquare else { return [] }
        return Set(engine.legalMoves(in: state).filter { $0.from == selectedSquare }.map(\.to))
    }
    func records(tier: RuleTier, difficulty: Difficulty) -> [PlaytestRecord] {
        playtestRecords.filter { $0.tier == tier && $0.difficulty == difficulty }
    }
    func tierName(_ candidate: RuleTier) -> String {
        switch candidate { case .intro: "入門"; case .basic: "基本"; case .advanced: "応用"; case .official: "正式" }
    }
    func difficultyName(_ candidate: Difficulty) -> String {
        switch candidate { case .easy: "やさしい"; case .normal: "ふつう"; case .hard: "難しい"; case .master: "名人" }
    }
    func styleName(_ opponent: Opponent) -> String {
        switch opponent.archetype {
        case "tutorial_aggressor": "連携攻撃"
        case "flanker": "側面展開"
        case "rush": "速攻"
        case "zoning": "間合い支配"
        case "balanced_connector": "連携均衡"
        case "counter": "反撃"
        case "center_control": "中央制圧"
        case "precision_counter": "精密反撃"
        case "trickster": "奇襲"
        case "adaptive": "適応"
        case "fortress": "要塞守備"
        case "long_plan": "長期構想"
        case "commander": "攻守転換"
        case "final_all_rounder": "全対応"
        default: "均衡"
        }
    }
    private func tierIndex(_ candidate: RuleTier) -> Int { RuleTier.allCases.firstIndex(of: candidate) ?? 0 }

    private func unlockNextOpponentIfNeeded(after defeated: Opponent) {
        guard unlockedOpponentCount < opponents.count,
              let defeatedIndex = opponents.firstIndex(where: { $0.id == defeated.id }),
              defeatedIndex == unlockedOpponentCount - 1 else { return }
        unlockedOpponentCount += 1
        UserDefaults.standard.set(unlockedOpponentCount, forKey: unlockedOpponentKey)
        newlyUnlockedOpponent = opponents[unlockedOpponentCount - 1]
    }

    private func recordPlaytest(result: String) {
        guard !didRecordCurrentMatch, let state, let opponent = selectedOpponent else { return }
        didRecordCurrentMatch = true
        let duration = max(0, Int(Date().timeIntervalSince(matchStartedAt ?? Date())))
        let record = PlaytestRecord(
            id: UUID(), playedAt: Date(), opponentID: opponent.id, opponentName: opponent.name,
            difficulty: difficulty, tier: tier, result: result,
            plyCount: state.plyCount, durationSeconds: duration
        )
        playtestRecords.insert(record, at: 0)
        if playtestRecords.count > 200 { playtestRecords = Array(playtestRecords.prefix(200)) }
        if let data = try? JSONEncoder().encode(playtestRecords) {
            UserDefaults.standard.set(data, forKey: playtestKey)
        }
    }

    private func loadPlaytestRecords() {
        guard let data = UserDefaults.standard.data(forKey: playtestKey),
              let records = try? JSONDecoder().decode([PlaytestRecord].self, from: data) else { return }
        playtestRecords = records
    }

    private enum DialogueCategory { case encounter, select, win, lose, rematch }

    private func line(for opponent: Opponent, category: DialogueCategory, salt: Int) -> String {
        guard let dialogue = dialogueByID[opponent.id] else { return "" }
        let lines: [String]
        switch category {
        case .encounter: lines = dialogue.lines.encounter
        case .select: lines = dialogue.lines.select
        case .win: lines = dialogue.lines.win
        case .lose: lines = dialogue.lines.lose
        case .rematch: lines = dialogue.lines.rematch
        }
        guard !lines.isEmpty else { return "" }
        return lines[abs(opponent.order + salt) % lines.count]
    }

    private func reactToPlayerMove(_ move: ShichijinMove, state: ShichijinState) {
        let checked = engine.status(of: state) == .check(.blue)
        currentScene = move.capture != nil || checked ? .worried : .idle
        if move.capture != nil || checked { currentDialogue = tacticalLine(\.threatened, salt: state.plyCount) }
        else { currentDialogue = "" }
    }

    private func reactToCPUMove(_ move: ShichijinMove, state: ShichijinState) {
        let checked = engine.status(of: state) == .check(.red)
        if move.promotion { currentScene = .awakening; currentDialogue = tacticalLine(\.promotion, salt: state.plyCount) }
        else if checked { currentScene = .skill; currentDialogue = tacticalLine(\.check, salt: state.plyCount) }
        else if move.capture != nil { currentScene = .attack; currentDialogue = tacticalLine(\.capture, salt: state.plyCount) }
        else { currentScene = .happy; currentDialogue = "" }
    }

    private func tacticalLine(_ keyPath: KeyPath<TacticalDialogueLines, [String]>, salt: Int) -> String {
        guard let opponent = selectedOpponent,
              let dialogue = tacticalDialogueByID[opponent.id] else { return currentDialogue }
        let lines = dialogue.reactions[keyPath: keyPath]
        guard !lines.isEmpty else { return currentDialogue }
        return lines[abs(opponent.order + salt) % lines.count]
    }
}
