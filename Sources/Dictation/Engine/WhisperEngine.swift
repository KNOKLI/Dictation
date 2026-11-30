import Foundation
import CWhisper

/// Обёртка над whisper.cpp. Вся работа — на своей очереди, чтобы не тормозить интерфейс.
final class WhisperEngine: @unchecked Sendable {
    private var ctx: UnsafeMutableRawPointer?
    private let queue = DispatchQueue(label: "dictation.whisper", qos: .userInitiated)

    func load(path: String) async -> Bool {
        await withCheckedContinuation { cont in
            queue.async {
                if self.ctx == nil { self.ctx = dw_init(path) }
                cont.resume(returning: self.ctx != nil)
            }
        }
    }

    func transcribe(_ samples: [Float], language: String, prompt: String?) async -> String? {
        await withCheckedContinuation { cont in
            queue.async {
                guard let ctx = self.ctx else { return cont.resume(returning: nil) }
                // whisper не любит совсем короткие куски — добиваем тишиной до 1.1 с
                var pcm = samples
                if pcm.count < 17_600 { pcm += [Float](repeating: 0, count: 17_600 - pcm.count) }
                let threads = Int32(max(2, min(8, ProcessInfo.processInfo.activeProcessorCount - 2)))
                let result: String? = pcm.withUnsafeBufferPointer { buf in
                    guard let raw = dw_transcribe(ctx, buf.baseAddress, Int32(buf.count),
                                                  language, prompt ?? "", threads) else { return nil }
                    defer { dw_free_string(raw) }
                    return String(cString: raw)
                }
                cont.resume(returning: result)
            }
        }
    }

    /// Выгружает модель (обязательно перед выходом — иначе Metal падает при завершении).
    func unload() {
        queue.sync {
            if let ctx { dw_free(ctx) }
            ctx = nil
        }
    }

    deinit { if let ctx { dw_free(ctx) } }
}
