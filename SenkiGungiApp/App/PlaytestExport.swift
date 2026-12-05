import Foundation
import CoreTransferable
import UniformTypeIdentifiers

enum PlaytestExport {
    enum ExportError: Error {
        case stringEncodingFailed
    }

    struct CSVFile: Transferable {
        let data: Data

        static var transferRepresentation: some TransferRepresentation {
            FileRepresentation(exportedContentType: .commaSeparatedText) { file in
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("SenkiGungi_Playtest.csv")
                try file.data.write(to: url, options: .atomic)
                return SentTransferredFile(url)
            }
        }
    }

    static func csv(from records: [GameViewModel.PlaytestRecord]) -> String {
        let header = ["対局日時", "対戦相手ID", "対戦相手", "難易度", "ルール段階", "結果", "手数", "所要秒数"]
        let rows = records.map { record in
            [
                iso8601.string(from: record.playedAt),
                record.opponentID,
                record.opponentName,
                record.difficulty.rawValue,
                record.tier.rawValue,
                record.result,
                String(record.plyCount),
                String(record.durationSeconds)
            ].map(escapeCSV).joined(separator: ",")
        }
        return ([header.map(escapeCSV).joined(separator: ",")] + rows).joined(separator: "\n") + "\n"
    }

    static func csvData(from records: [GameViewModel.PlaytestRecord]) throws -> Data {
        guard let data = csv(from: records).data(using: .utf8) else {
            throw ExportError.stringEncodingFailed
        }
        return data
    }

    static func csvFile(from records: [GameViewModel.PlaytestRecord]) -> CSVFile {
        CSVFile(data: (try? csvData(from: records)) ?? Data())
    }

    static func jsonData(from records: [GameViewModel.PlaytestRecord]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(records)
    }

    static func json(from records: [GameViewModel.PlaytestRecord]) throws -> String {
        guard let string = String(data: try jsonData(from: records), encoding: .utf8) else {
            throw ExportError.stringEncodingFailed
        }
        return string + "\n"
    }

    private static let iso8601: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static func escapeCSV(_ value: String) -> String {
        guard value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") else {
            return value
        }
        return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}
