import Foundation

/// Скачивает все файлы модели во временную папку и проверяет их перед установкой.
final class ModelDownloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let model: SpeechModel
    private let assets: [ModelAsset]
    private let staging: URL
    private let onProgress: @MainActor (Double) -> Void
    private let onFinish: @MainActor (Error?) -> Void
    private var index = 0
    private var completedBytes: Int64 = 0
    private var saveError: Error?

    init(model: SpeechModel, onProgress: @escaping @MainActor (Double) -> Void,
         onFinish: @escaping @MainActor (Error?) -> Void) {
        self.model = model
        self.assets = model.assets
        staging = model.directory.appendingPathComponent(".download-\(UUID())", isDirectory: true)
        self.onProgress = onProgress
        self.onFinish = onFinish
    }

    @MainActor
    func start() {
        do {
            try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
            let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
            session.downloadTask(with: assets[0].url).resume()
        } catch {
            onFinish(error)
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData _: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let asset = assets[index]
        let expected = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : asset.bytes
        let fraction = min(1, Double(totalBytesWritten) / Double(expected))
        let progress = (Double(completedBytes) + Double(asset.bytes) * fraction) / Double(model.downloadBytes)
        DispatchQueue.main.async { self.onProgress(progress) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        do {
            guard (downloadTask.response as? HTTPURLResponse)?.statusCode == 200 else {
                throw InvalidModelDownload()
            }
            let asset = assets[index]
            try asset.verify(location)
            try FileManager.default.moveItem(at: location, to: staging.appendingPathComponent(asset.name))
        } catch {
            saveError = error
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error ?? saveError {
            finish(session, error: error)
            return
        }
        completedBytes += assets[index].bytes
        index += 1
        if index < assets.count {
            session.downloadTask(with: assets[index].url).resume()
            return
        }

        do {
            let files = FileManager.default
            for asset in assets {
                let file = staging.appendingPathComponent(asset.name)
                let destination = model.directory.appendingPathComponent(asset.name)
                if files.fileExists(atPath: destination.path) {
                    _ = try files.replaceItemAt(destination, withItemAt: file)
                } else {
                    try files.moveItem(at: file, to: destination)
                }
            }
            finish(session, error: nil)
        } catch {
            finish(session, error: error)
        }
    }

    private func finish(_ session: URLSession, error: Error?) {
        try? FileManager.default.removeItem(at: staging)
        DispatchQueue.main.async { self.onFinish(error) }
        session.finishTasksAndInvalidate()
    }
}
