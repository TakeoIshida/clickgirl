import Foundation

public enum GameDataLoader {
    public static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .useDefaultKeys
        return try decoder.decode(type, from: data)
    }

    public static func load<T: Decodable>(_ type: T.Type, from url: URL) throws -> T {
        try decode(type, from: Data(contentsOf: url))
    }
}

public enum AssetUsePolicy: Sendable { case productionOnly, allowPrototypeInDevelopment }

public struct ResolvedAsset: Equatable, Sendable {
    public enum Source: String, Sendable { case production, prototype }
    public let relativePath: String
    public let source: Source
}

public struct AssetResolver: Sendable {
    public let catalog: AssetCatalog
    public init(catalog: AssetCatalog) { self.catalog = catalog }

    public func resolve(characterId: String, scene: SceneKey, policy: AssetUsePolicy) throws -> ResolvedAsset {
        guard let entry = catalog.characters.first(where: { $0.characterId == characterId }),
              let asset = entry.scenes[scene.rawValue] else { throw DataError.missingAsset(characterId, scene) }
        if asset.productionReady { return .init(relativePath: asset.productionPath, source: .production) }
        if case .allowPrototypeInDevelopment = policy, asset.prototypeAvailable {
            return .init(relativePath: asset.prototypePath, source: .prototype)
        }
        throw DataError.missingAsset(characterId, scene)
    }
}
