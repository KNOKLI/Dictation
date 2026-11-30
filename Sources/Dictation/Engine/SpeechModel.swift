import Foundation
import CryptoKit

enum SpeechModel: String, CaseIterable, Identifiable {
    case whisper, gigaAM

    var id: Self { self }

    var displayName: String {
        switch self {
        case .whisper: "Whisper Large v3 Turbo"
        case .gigaAM: "GigaAM-v4"
        }
    }

    private static let modelsDirectory = AppPaths.support.appendingPathComponent("Models", isDirectory: true)

    var directory: URL {
        switch self {
        case .whisper: Self.modelsDirectory
        case .gigaAM: Self.modelsDirectory.appendingPathComponent("GigaAM-v4", isDirectory: true)
        }
    }

    private static let whisperFile = ModelAsset(
        name: "ggml-large-v3-turbo-q5_0.bin", bytes: 574_041_195,
        source: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main"
    )
    private static let gigaAMSource =
        "https://huggingface.co/ai-babai/gigaam-v4-onnx/resolve/d39e2a200f596315acef7003d246b65a73e9a327/ctc-e2e"
    private static let gigaAMWeights = ModelAsset(
        name: "model.int8.onnx", bytes: 242_080_937, source: gigaAMSource,
        checksum: "0f61ec8ca69517cb68e24531c5000053b80ab84cf7071cc294571edfae493462"
    )
    private static let gigaAMTokens = ModelAsset(
        name: "tokens.txt", bytes: 843, source: gigaAMSource,
        checksum: "c6a37fab667d53c37e66835c90083808daa116c3993c5e93ce518b5a3896de6e"
    )

    var assets: [ModelAsset] {
        switch self {
        case .whisper: [Self.whisperFile]
        case .gigaAM: [Self.gigaAMTokens, Self.gigaAMWeights]
        }
    }

    static var whisperModelFile: URL {
        let quantized = modelsDirectory.appendingPathComponent(whisperFile.name)
        let full = modelsDirectory.appendingPathComponent("ggml-large-v3-turbo.bin")
        if !FileManager.default.fileExists(atPath: quantized.path),
           FileManager.default.fileExists(atPath: full.path) { return full }
        return quantized
    }

    var downloadBytes: Int64 { assets.reduce(0) { $0 + $1.bytes } }
    var downloadSize: String { ByteCountFormatter.string(fromByteCount: downloadBytes, countStyle: .file) }

    private var installedBytes: Int64? {
        if self == .whisper { return Self.fileSize(Self.whisperModelFile) }
        return Self.gigaAMFiles.isEmpty ? nil : downloadBytes
    }

    var exists: Bool { installedBytes != nil }

    var sizeDescription: String {
        guard let size = installedBytes, size > 0 else { return "—" }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    struct GigaAMFiles {
        let directory: URL

        var weights: URL { directory.appendingPathComponent(gigaAMWeights.name) }
        var tokens: URL { directory.appendingPathComponent(gigaAMTokens.name) }

        var hasExpectedSizes: Bool {
            fileSize(weights) == gigaAMWeights.bytes && fileSize(tokens) == gigaAMTokens.bytes
        }

        func verify() throws {
            try gigaAMTokens.verify(tokens)
            try gigaAMWeights.verify(weights)
        }
    }

    static var gigaAMFiles: [GigaAMFiles] {
        let bundled = Bundle.main.resourceURL?.appendingPathComponent("GigaAM-v4", isDirectory: true)
        return [bundled, SpeechModel.gigaAM.directory].compactMap { $0 }
            .map(GigaAMFiles.init(directory:)).filter(\.hasExpectedSizes)
    }

    static func fileSize(_ url: URL) -> Int64? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        guard attributes?[.type] as? FileAttributeType == .typeRegular else { return nil }
        return (attributes?[.size] as? NSNumber)?.int64Value
    }
}

struct ModelAsset {
    let name: String
    let bytes: Int64
    let source: String
    var checksum: String? = nil

    var url: URL { URL(string: source)!.appendingPathComponent(name) }

    func verify(_ file: URL) throws {
        let size = SpeechModel.fileSize(file)
        guard let checksum else {
            guard (size ?? 0) > 100_000_000 else { throw InvalidModelDownload() }
            return
        }
        guard size == bytes else { throw InvalidModelDownload() }
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hash = SHA256()
        while let data = try handle.read(upToCount: 1_048_576), !data.isEmpty {
            hash.update(data: data)
        }
        let actual = hash.finalize().map { String(format: "%02x", $0) }.joined()
        guard actual == checksum else { throw InvalidModelDownload() }
    }
}

struct InvalidModelDownload: LocalizedError {
    var errorDescription: String? { "Скачанный файл модели неполный или повреждён. Попробуй скачать его ещё раз." }
}

enum AppPaths {
    static var support: URL {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Dictation", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
