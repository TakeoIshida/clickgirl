import SwiftUI

struct RuleReferenceView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    overview
                    tierSection
                    pieceSection
                    endingSection
                }
                .padding()
            }
            .background(Color(red: 0.06, green: 0.06, blue: 0.1).ignoresSafeArea())
            .navigationTitle("遊び方")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var overview: some View {
        RuleCard(title: "七陣戦", symbol: "square.grid.3x3.fill") {
            Text("紅軍のあなたと蒼軍のCPUが交互に一手ずつ動かす、1対1の盤上戦。相手の王を捕らえれば勝利だよ。")
        }
    }

    private var tierSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("4つのルール段階")
            TierRow(name: "入門", board: "5×5", detail: "王・将・槍で移動と捕獲を覚える", limit: "60手")
            TierRow(name: "基本", board: "7×7", detail: "弓が加わり、射線と間合いを使う", limit: "80手")
            TierRow(name: "応用", board: "7×7", detail: "斥候・昇格・同一局面3回の反復が加わる", limit: "100手")
            TierRow(name: "正式", board: "7×7", detail: "全ルールを使う完全対局", limit: "120手")
            Text("勝利すると次の段階が解放される。解放済みの段階はいつでも遊び直せるよ。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var pieceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("6種類の駒")
            PieceRule(mark: "K", name: "王", rule: "周囲8方向へ1マス。捕られると敗北")
            PieceRule(mark: "G", name: "将", rule: "縦横へ最大2マス")
            PieceRule(mark: "L", name: "槍", rule: "縦横へ1マス、前方のみ2マスまで")
            PieceRule(mark: "A", name: "弓", rule: "斜めへ最大2マス")
            PieceRule(mark: "S", name: "斥候", rule: "前・左右へ移動し、斜め前を捕獲")
            PieceRule(mark: "V", name: "先鋒", rule: "斥候が最奥へ到達して昇格。周囲8方向へ1マス")
            Text("将・槍・弓は途中の駒を飛び越えられない。味方のいるマスへは移動できないよ。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var endingSection: some View {
        RuleCard(title: "終局と裁定", symbol: "flag.checkered") {
            VStack(alignment: .leading, spacing: 8) {
                Label("相手の王を捕らえると即勝利", systemImage: "crown.fill")
                Label("合法手がなく王手なら敗北、王手でなければ引き分け", systemImage: "shield.fill")
                Label("反復・無進展・手数上限では盤面点で勝敗を裁定", systemImage: "scalemass.fill")
                Text("盤面点は駒の価値、前進、中央支配から計算し、同点だけ引き分けになる。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.title3.bold()).foregroundStyle(.yellow) }
}

private struct RuleCard<Content: View>: View {
    let title: String
    let symbol: String
    let content: Content

    init(title: String, symbol: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol).font(.title3.bold()).foregroundStyle(.yellow)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct TierRow: View {
    let name: String
    let board: String
    let detail: String
    let limit: String

    var body: some View {
        HStack(spacing: 12) {
            Text(name).font(.headline).frame(width: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(board)　\(detail)").font(.subheadline)
                Text("上限 \(limit)").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct PieceRule: View {
    let mark: String
    let name: String
    let rule: String

    var body: some View {
        HStack(spacing: 12) {
            Text(mark)
                .font(.headline.monospaced())
                .frame(width: 38, height: 38)
                .background(Color.blue.opacity(0.65), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.headline)
                Text(rule).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

private struct RuleReferenceView_Previews: PreviewProvider {
    static var previews: some View { RuleReferenceView() }
}
