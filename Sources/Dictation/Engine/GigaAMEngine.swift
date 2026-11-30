import Foundation
import CGigaAM

final class GigaAMEngine: @unchecked Sendable {
    private var loaded: (recognizer: OpaquePointer, directory: URL)?
    private let queue = DispatchQueue(label: "dictation.gigaam", qos: .userInitiated)

    func load() async -> URL? {
        await withCheckedContinuation { continuation in
            queue.async {
                if let loaded = self.loaded {
                    continuation.resume(returning: loaded.directory)
                    return
                }
                for files in SpeechModel.gigaAMFiles where (try? files.verify()) != nil {
                    if let recognizer = dg_init(files.weights.path, files.tokens.path) {
                        self.loaded = (recognizer, files.directory)
                        continuation.resume(returning: files.directory)
                        return
                    }
                }
                continuation.resume(returning: nil)
            }
        }
    }

    func transcribe(_ samples: [Float]) async -> String? {
        await withCheckedContinuation { continuation in
            queue.async {
                guard let recognizer = self.loaded?.recognizer else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: Self.decode(samples, with: recognizer))
            }
        }
    }

    func unload() {
        queue.sync {
            if let loaded { dg_free(loaded.recognizer) }
            loaded = nil
        }
    }

    deinit { if let loaded { dg_free(loaded.recognizer) } }

    private static let sampleRate = 16_000

    private static func decode(_ samples: [Float], with recognizer: OpaquePointer) -> String? {
        samples.withUnsafeBufferPointer { audio in
            guard let base = audio.baseAddress else { return "" }
            var parts: [String] = []
            var start = 0
            while start < audio.count {
                let end = segmentEnd(in: audio, from: start)
                guard audio[start..<end].contains(where: { abs($0) > 0.001 }) else {
                    start = end
                    continue
                }
                guard let text = dg_transcribe(recognizer, base + start, Int32(end - start)) else { return nil }
                defer { free(text) }
                let part = String(cString: text).trimmingCharacters(in: .whitespacesAndNewlines)
                if !part.isEmpty { parts.append(part) }
                start = end
            }
            return parts.joined(separator: " ")
        }
    }

    /// CTC принимает до 30 секунд. Длинную запись делим в самом тихом месте
    /// между 20-й и 25-й секундами каждого сегмента, сохраняя все отсчёты.
    private static func segmentEnd(in audio: UnsafeBufferPointer<Float>, from start: Int) -> Int {
        guard audio.count - start > 30 * sampleRate else { return audio.count }
        let window = sampleRate / 10
        var bestEnergy = Float.infinity
        var boundary = start + 25 * sampleRate
        for center in stride(from: boundary, through: start + 20 * sampleRate, by: -window / 2) {
            let begin = center - window / 2
            let energy = audio[begin..<(begin + window)].reduce(Float.zero) { $0 + $1 * $1 }
            if energy < bestEnergy {
                bestEnergy = energy
                boundary = center
            }
        }
        return boundary
    }
}
