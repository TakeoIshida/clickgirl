import SwiftUI
import UIKit
import GoogleMobileAds

struct ContentView: View {
    @StateObject private var game = GameViewModel()
    @State private var showingRules = false
    private let red = Color(red: 0.55, green: 0.08, blue: 0.12)
    var body: some View {
        ZStack {
            Image("tutorial_war_room")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
                .accessibilityHidden(true)
            LinearGradient(
                colors: [.black.opacity(0.72), Color(red: 0.05, green: 0.04, blue: 0.1).opacity(0.78)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            switch game.screen {
            case .title: title
            case .tutorial: firstPlayTutorial
            case .select: characterSelect
            case .setup: setup
            case .match: match
            case .result: result
            case .playtest: playtest
            }
        }.preferredColorScheme(.dark)
    }
    private var title: some View {
        ScrollView { VStack(spacing: 20) {
            characterImage(named: "char_01_base")
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 280)
                .accessibilityHidden(true)
            Text("戦姫軍儀")
                .font(.system(size: 44, weight: .black, design: .serif))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .accessibilityAddTraits(.isHeader)
            Text("紅と蒼、七陣を制す者は誰か")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(game.hasCompletedFirstPlayTutorial ? "対局を始める" : "初回チュートリアルを始める") { game.begin() }.buttonStyle(GoldButton())
            Button("プレイテスト記録") { game.showPlaytest() }.foregroundStyle(.secondary)
            Button("遊び方・ルール") { showingRules = true }.foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal)
        .padding(.vertical, 24)
        }.sheet(isPresented: $showingRules) { RuleReferenceView() }
    }

    private var firstPlayTutorial: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    Text("初回チュートリアル")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text("\(min(game.tutorialStep + 1, 5)) / 5")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: Double(min(game.tutorialStep + 1, 5)), total: 5)
                    .tint(.yellow)

                if game.tutorialStep == 0 {
                    TutorialCard(
                        symbol: "crown.fill",
                        title: "勝利条件",
                        text: "あなたは紅軍、ミオは蒼軍。一手ずつ交互に駒を動かし、相手の王を捕らえれば勝利だよ。",
                        notes: ["自分の駒を選び、移動先を選ぶ", "味方の駒がいるマスには動けない", "相手の駒がいるマスへ動くと捕獲"]
                    )
                    Button("次へ") { game.advanceTutorial() }.buttonStyle(GoldButton())
                } else if game.tutorialStep == 1 {
                    TutorialCard(
                        symbol: "checkerboard.rectangle",
                        title: "入門ルールの駒",
                        text: "最初は5×5の盤で、王・将・槍の3種類を使うよ。",
                        notes: ["王：周囲8方向へ1マス", "将：縦横へ最大2マス", "槍：縦横へ1マス、前方は2マスまで"]
                    )
                    Button("次へ") { game.advanceTutorial() }.buttonStyle(GoldButton())
                } else if game.tutorialStep == 2 {
                    TutorialCard(
                        symbol: "hand.tap.fill",
                        title: "操作方法",
                        text: "紅軍の駒をタップすると、動けるマスが黄色く表示されるよ。続けて黄色いマスをタップすると移動する。",
                        notes: ["黄色い丸：移動できる空きマス", "照準マーク：捕獲できる相手の駒", "選び直すときは別の紅軍の駒をタップ"]
                    )
                    Button("盤面で練習する") { game.advanceTutorial() }.buttonStyle(GoldButton())
                } else if game.tutorialStep == 3 {
                    characterImage(named: "char_04_idle")
                        .resizable().scaledToFit().frame(maxHeight: 150).accessibilityHidden(true)
                    Text("ミオと一手ずつ動かしてみよう")
                        .font(.headline)
                    Text(game.tutorialMessage)
                        .font(.subheadline.bold())
                        .foregroundStyle(.yellow)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.updatesFrequently)
                    VictoryRuleBanner()
                    if let state = game.state {
                        BoardView(state: state, selected: game.selectedSquare, legalTargets: game.legalTargets(), tap: game.tapTutorial)
                    }
                    if game.tutorialCPUThinking {
                        ProgressView("ミオが考え中…")
                    }
                    Text("この練習は紅軍とミオが1手ずつ動かすと完了。本対局では、先に相手の王を捕らえた側が勝ちだよ。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                } else {
                    characterImage(named: "char_04_happy")
                        .resizable().scaledToFit().frame(maxHeight: 260).accessibilityHidden(true)
                    Text("チュートリアル完了")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text("駒を選び、合法手へ動かし、CPUと交互に指す流れを覚えたよ。次はミオとの本対局へ進もう。")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    Button("対戦相手選択へ") { game.completeFirstPlayTutorial() }.buttonStyle(GoldButton())
                }
            }
            .padding()
        }
    }
    private var characterSelect: some View {
        NavigationStack {
            ScrollView { LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 14) {
                ForEach(game.opponents, id: \.id) { cpu in
                    let unlocked = game.isOpponentUnlocked(cpu)
                    Button { game.choose(cpu) } label: {
                        VStack(spacing: 4) {
                            if unlocked {
                                characterImage(named: "\(cpu.id)_base").resizable().scaledToFit().frame(height: 180).accessibilityHidden(true)
                                if cpu.order == 1 {
                                    Text("最初の対戦相手")
                                        .font(.caption2.bold())
                                        .foregroundStyle(.yellow)
                                }
                                Text(cpu.name).font(.headline)
                                Text(cpu.epithet).font(.caption).foregroundStyle(.secondary)
                                Text(game.styleName(cpu)).font(.caption2.bold()).padding(.horizontal, 8).padding(.vertical, 3).background(Color.yellow.opacity(0.18), in: Capsule())
                            } else {
                                characterImage(named: "\(cpu.id)_base").renderingMode(.template).resizable().scaledToFit().frame(height: 180).foregroundStyle(Color.gray.opacity(0.55)).accessibilityHidden(true)
                                Image(systemName: "lock.fill").foregroundStyle(.secondary)
                                Text("未解放").font(.caption.bold()).foregroundStyle(.secondary)
                            }
                        }.frame(maxWidth: .infinity).padding(8).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                    }.buttonStyle(.plain).disabled(!unlocked)
                        .accessibilityLabel(unlocked ? "対戦相手、\(cpu.name)" : "未解放の対戦相手")
                }
            }.padding() }.navigationTitle("対戦相手")
        }
    }
    private var setup: some View {
        ScrollView { VStack(spacing: 18) {
            if let cpu = game.selectedOpponent {
                characterImage(named: "\(cpu.id)_select").resizable().scaledToFit().frame(maxHeight: 310).accessibilityHidden(true)
                Text(cpu.name).font(.largeTitle.bold()); Text(cpu.epithet).foregroundStyle(.secondary)
                Text(game.styleName(cpu)).font(.headline).foregroundStyle(.yellow)
                if !game.currentDialogue.isEmpty { DialogueBubble(text: game.currentDialogue) }
                VStack(alignment: .leading, spacing: 5) {
                    Label(cpu.strength, systemImage: "bolt.fill").foregroundStyle(.green)
                    Label(cpu.weakness, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }.font(.caption).frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("ルール段階").font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ForEach(RuleTier.allCases, id: \.self) { candidate in
                        Button {
                            if game.isUnlocked(candidate) { game.tier = candidate }
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: game.isUnlocked(candidate) ? "seal.fill" : "lock.fill")
                                Text(game.tierName(candidate)).font(.caption.bold())
                            }.frame(maxWidth: .infinity).padding(.vertical, 8)
                                .background(game.tier == candidate ? Color.yellow.opacity(0.28) : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                        }.buttonStyle(.plain).opacity(game.isUnlocked(candidate) ? 1 : 0.42)
                            .disabled(!game.isUnlocked(candidate))
                            .accessibilityLabel("\(game.tierName(candidate))ルール\(game.isUnlocked(candidate) ? "" : "、未解放")")
                    }
                }
                Text(game.tier == .intro ? "5×5で移動と捕獲を覚える" : game.tier == .basic ? "7×7で弓と槍を使う" : game.tier == .advanced ? "斥候と昇格が加わる" : "全ルール・正式対局")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Picker("難易度", selection: $game.difficulty) { ForEach(Difficulty.allCases, id: \.self) { Text(game.difficultyName($0)).tag($0) } }.pickerStyle(.segmented)
            Button("この条件で対局") { game.start() }.buttonStyle(GoldButton())
            Button("相手を選び直す") { game.backToSelect() }.foregroundStyle(.secondary)
        }.padding() }
    }
    private var match: some View {
        VStack(spacing: 8) {
            HStack {
                VStack(alignment: .leading) { Text(game.selectedOpponent?.name ?? "CPU").font(.headline); Text(game.cpuThinking ? "思考中…" : "蒼軍").font(.caption) }
                Spacer()
                characterImage(named: "\(game.selectedOpponent?.id ?? "char_08")_\(game.currentScene.rawValue)").resizable().scaledToFit().frame(height: 100).accessibilityHidden(true)
            }.padding(.horizontal)
            if !game.currentDialogue.isEmpty { DialogueBubble(text: game.currentDialogue).padding(.horizontal) }
            if let state = game.state { BoardView(state: state, selected: game.selectedSquare, legalTargets: game.legalTargets(), tap: game.tap) }
            Text(game.state?.sideToMove == .red ? "あなたの手番" : "CPUの手番").font(.headline).accessibilityAddTraits(.updatesFrequently)
            HStack {
                Text(game.tier.rawValue.uppercased())
                Spacer()
                Text("\(game.state?.plyCount ?? 0)手").foregroundStyle(.secondary)
                Button("投了") { game.resign() }.foregroundStyle(.red)
            }.padding(.horizontal)
        }
    }
    private var result: some View {
        ScrollView { VStack(spacing: 20) {
            if let cpu = game.selectedOpponent { characterImage(named: "\(cpu.id)_\(game.currentScene.rawValue)").resizable().scaledToFit().frame(maxHeight: 380).accessibilityHidden(true) }
            Text(game.resultText).font(.system(size: 48, weight: .black, design: .serif)).accessibilityAddTraits([.isHeader, .updatesFrequently])
            if !game.currentDialogue.isEmpty { DialogueBubble(text: game.currentDialogue) }
            if let unlocked = game.newlyUnlockedTier {
                Text("新しいルール「\(game.tierName(unlocked))」を解放")
                    .font(.headline).foregroundStyle(.yellow).multilineTextAlignment(.center)
            }
            if let unlocked = game.newlyUnlockedOpponent {
                Text("新しい対戦相手「\(unlocked.name)」を解放")
                    .font(.headline).foregroundStyle(.yellow).multilineTextAlignment(.center)
            }
            if let review = game.review {
                MoveReview(board: review.board, move: review.move)
                    .id(review.id)
            }
            Button("再戦") { game.rematch() }.buttonStyle(GoldButton())
            Button("対戦相手を選ぶ") { game.backToSelect() }
        }.padding() }
    }

    private var playtest: some View {
        NavigationStack {
            List {
                Section("集計") {
                    ForEach(RuleTier.allCases, id: \.self) { tier in
                        ForEach(Difficulty.allCases, id: \.self) { difficulty in
                            let records = game.records(tier: tier, difficulty: difficulty)
                            if !records.isEmpty {
                                let wins = records.filter { $0.result == "勝利" }.count
                                let averagePly = records.map(\.plyCount).reduce(0, +) / records.count
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text("\(game.tierName(tier)) / \(game.difficultyName(difficulty))")
                                        Text("\(records.count)局・勝率 \(wins * 100 / records.count)%")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text("平均 \(averagePly)手").font(.caption)
                                }
                            }
                        }
                    }
                    if game.playtestRecords.isEmpty { Text("対局すると結果が自動で記録されるよ").foregroundStyle(.secondary) }
                }
                Section("最近の対局") {
                    ForEach(game.playtestRecords.prefix(30)) { record in
                        HStack {
                            VStack(alignment: .leading) {
                                Text("\(record.opponentName)　\(record.result)")
                                Text("\(game.tierName(record.tier)) / \(game.difficultyName(record.difficulty))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(record.plyCount)手\n\(record.durationSeconds)秒")
                                .font(.caption).multilineTextAlignment(.trailing)
                        }
                    }
                }
                if !game.playtestRecords.isEmpty {
                    Section("書き出し") {
                        ShareLink(
                            item: PlaytestExport.csvFile(from: game.playtestRecords),
                            preview: SharePreview("戦姫軍儀プレイテスト.csv")
                        ) {
                            Label("CSVファイルを共有", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationTitle("プレイテスト")
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("戻る") { game.backToTitle() } } }
        }
    }

    private func characterImage(named name: String) -> Image {
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let image = UIImage(contentsOfFile: url.path) {
            return Image(uiImage: image)
        }
        return Image(systemName: "person.crop.rectangle")
    }
}

private struct TutorialCard: View {
    let symbol: String
    let title: String
    let text: String
    let notes: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: symbol)
                .font(.title2.bold())
                .foregroundStyle(.yellow)
            Text(text)
                .font(.body)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(notes, id: \.self) { note in
                    Label(note, systemImage: ["王": PieceKind.sovereign.emblem, "将": PieceKind.general.emblem, "槍": PieceKind.lancer.emblem][String(note.prefix(1))] ?? "checkmark.circle.fill")
                        .font(.subheadline)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct VictoryRuleBanner: View {
    var body: some View {
        VStack(spacing: 8) {
            Label("勝利：蒼軍の「王」を捕らえる", systemImage: "crown.fill")
                .foregroundStyle(.yellow)
            Label("敗北：紅軍の「王」を捕らえられる", systemImage: "shield.slash.fill")
                .foregroundStyle(.red.opacity(0.9))
        }
        .font(.subheadline.bold())
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(.black.opacity(0.56), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.yellow.opacity(0.35)))
        .accessibilityElement(children: .combine)
    }
}

private struct BoardView: View {
    let state: ShichijinState; let selected: Square?; let legalTargets: Set<Square>; let tap: (Square) -> Void
    var body: some View {
        let cellSize: CGFloat = state.boardSize == 5 ? 56 : 45
        let boardWidth = CGFloat(state.boardSize) * cellSize + CGFloat(state.boardSize - 1) * 2 + 12
        GeometryReader { geometry in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    VStack(spacing: 2) {
                        ForEach((1...state.boardSize).reversed(), id: \.self) { rank in
                            HStack(spacing: 2) {
                                ForEach(1...state.boardSize, id: \.self) { file in
                                    let square = Square(file: file, rank: rank)
                                    let piece = state.piece(at: square)
                                    Button { tap(square) } label: {
                                        ZStack {
                                            Rectangle()
                                                .fill(selected == square ? Color.yellow.opacity(0.5) : ((file + rank).isMultiple(of: 2) ? Color(red: 0.28, green: 0.16, blue: 0.08) : Color(red: 0.56, green: 0.37, blue: 0.16)))
                                            Rectangle()
                                                .stroke(Color.black.opacity(0.65), lineWidth: 1)
                                            if let piece {
                                                PieceToken(piece: piece)
                                            }
                                            if legalTargets.contains(square) {
                                                Image(systemName: piece == nil ? "circle.fill" : "square.dashed")
                                                    .font(piece == nil ? .caption : .title2.bold())
                                                    .foregroundStyle(.yellow)
                                                    .shadow(color: .black, radius: 2)
                                            }
                                        }
                                        .frame(width: cellSize, height: cellSize)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(cellLabel(square: square, piece: piece))
                                    .accessibilityValue(selected == square ? "選択中" : legalTargets.contains(square) && piece != nil ? "捕獲可能" : legalTargets.contains(square) ? "移動可能" : "")
                                    .accessibilityHint(piece?.side == .red ? "ダブルタップして駒を選択" : legalTargets.contains(square) ? "ダブルタップしてここへ移動" : "")
                                    .accessibilityAddTraits(selected == square ? .isSelected : [])
                                }
                            }
                        }
                    }
                    .padding(6)
                    .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.yellow.opacity(0.38), lineWidth: 1.5))
                    Spacer(minLength: 0)
                }
                .frame(minWidth: geometry.size.width)
            }
        }
        .frame(height: boardWidth)
    }

    private func cellLabel(square: Square, piece: ShichijinPiece?) -> String {
        guard let piece else { return "\(square.notation)、空きマス" }
        let army = piece.side == .red ? "紅軍" : "蒼軍"
        let name: String
        switch piece.kind {
        case .sovereign: name = "王"
        case .general: name = "将"
        case .lancer: name = "槍"
        case .archer: name = "弓"
        case .scout: name = "斥候"
        case .vanguard: name = "先鋒"
        }
        return "\(square.notation)、\(army)の\(name)"
    }
}

private extension PieceKind {
    var emblem: String {
        switch self {
        case .sovereign: "crown.fill"
        case .general: "shield.fill"
        case .lancer: "arrow.up.right"
        case .archer: "scope"
        case .scout: "eye.fill"
        case .vanguard: "bolt.fill"
        }
    }
}

private struct PieceToken: View {
    let piece: ShichijinPiece

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    LinearGradient(
                        colors: piece.side == .red
                            ? [Color(red: 0.78, green: 0.23, blue: 0.18), Color(red: 0.38, green: 0.04, blue: 0.05)]
                            : [Color(red: 0.12, green: 0.55, blue: 0.78), Color(red: 0.03, green: 0.16, blue: 0.38)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(red: 0.92, green: 0.74, blue: 0.32), lineWidth: 1.5))
                .shadow(color: .black.opacity(0.7), radius: 3, y: 2)
            GeometryReader { box in
                let size = min(box.size.width, box.size.height)
                VStack(spacing: 0) {
                    Image(systemName: piece.kind.emblem)
                        .resizable().scaledToFit()
                        .frame(width: size * 0.68, height: size * 0.46)
                        .foregroundStyle(Color(red: 1, green: 0.87, blue: 0.51))
                    Text(pieceName(piece.kind))
                        .font(.system(size: size * 0.39, weight: .black, design: .serif))
                        .foregroundStyle(.white)
                }
                .frame(width: size, height: size)
                .shadow(color: .black, radius: 1)
            }
        }
        .padding(5)
    }

    private func pieceName(_ kind: PieceKind) -> String {
        switch kind {
        case .sovereign: "王"
        case .general: "将"
        case .lancer: "槍"
        case .archer: "弓"
        case .scout: "斥"
        case .vanguard: "鋒"
        }
    }
}

private struct GoldButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.font(.headline).frame(maxWidth: .infinity).padding().background(Color(red:0.78,green:0.58,blue:0.18).opacity(configuration.isPressed ? 0.65 : 1), in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(.black) }
}

private struct DialogueBubble: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.subheadline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.15)))
    }
}


private struct MoveReview: View {
    private var useLiveAds: Bool {
        #if DEBUG || targetEnvironment(simulator)
        return false
        #else
        return Bundle.main.object(forInfoDictionaryKey: "EnableProductionRewards") as? Bool == true
            && Bundle.main.appStoreReceiptURL?.lastPathComponent == "receipt"
        #endif
    }

    let board: ShichijinState
    let move: ShichijinMove
    @State private var video: RewardedAd?
    @State private var unlocked = false
    @State private var failed = false
    @State private var selected: Square?

    var body: some View {
        VStack(spacing: 10) {
            if unlocked {
                Text("ミオと振り返る・最後の一手").font(.headline)
                Text("あなたは \(move.from.notation) から \(move.to.notation) へ動かしたよ。紅軍の駒を選んで、ほかの移動先も見てみよう。")
                let moves = ShichijinRulesEngine().legalMoves(in: board)
                let targets = Set(moves.filter { $0.from == selected }.map(\.to))
                BoardView(state: board, selected: selected, legalTargets: targets) { square in
                    selected = board.piece(at: square)?.side == .red ? square : nil
                }
            } else if failed {
                Text("広告を読み込めなかったよ。再戦や相手選択に進めるよ。").font(.caption)
            } else {
                Button(useLiveAds ? "広告を1本見てミオと最後の一手を振り返る" : "テスト広告を1本見てミオと最後の一手を振り返る") {
                    guard let ad = video else { return }
                    video = nil
                    ad.present(from: nil) { unlocked = true }
                }
                .disabled(video == nil)
                .foregroundStyle(.yellow)
            }
        }
        .task {
            MobileAds.shared.start(completionHandler: nil)
            do {
                video = try await RewardedAd.load(with: useLiveAds ? "ca-app-pub-8244563543256981/2136346070" : "ca-app-pub-3940256099942544/1712485313", request: Request())
            } catch {
                failed = true
            }
        }
    }
}
