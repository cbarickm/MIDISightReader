//
//  AudioLog.swift
//  MIDISightReader
//
//  A one-line-per-event log for everything the audio engine does: engine
//  start/stop, SoundFont loads, device changes, restarts, and notes sent.
//  Written to a file so a silent-audio report can be diagnosed after the fact.
//

import Foundation

final class AudioLog {
    /// The process-wide log the audio engine writes to.
    static let shared = AudioLog()

    /// Where the log lives. `~/Library/Logs/MIDISightReader/audio.log` on macOS.
    let fileURL: URL

    /// The log is rotated to `<name>.1` once it passes this many bytes.
    /// 2 MB holds a full 500-note evaluation several times over.
    let maxBytes: Int

    private let lock = NSLock()

    private static let stamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return formatter
    }()

    static func defaultFileURL() -> URL {
        let base: URL
        if let logs = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first {
            base = logs.appendingPathComponent("Logs/MIDISightReader", isDirectory: true)
        } else {
            base = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("MIDISightReader", isDirectory: true)
        }
        return base.appendingPathComponent("audio.log")
    }

    init(fileURL: URL? = nil, maxBytes: Int = 2 * 1024 * 1024) {
        self.fileURL = fileURL ?? Self.defaultFileURL()
        self.maxBytes = maxBytes
        try? FileManager.default.createDirectory(at: self.fileURL.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: self.fileURL.path) {
            FileManager.default.createFile(atPath: self.fileURL.path, contents: nil)
        }
    }

    /// Writes one timestamped line to the file and echoes it to stdout.
    func write(_ message: String) {
        lock.lock()
        defer { lock.unlock() }

        let line = "\(Self.stamp.string(from: Date())) \(message)\n"
        print("[audio] \(message)")
        guard let data = line.data(using: .utf8) else { return }

        rotateIfNeeded()

        if let handle = try? FileHandle(forWritingTo: fileURL) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        }
    }

    /// Keeps the file bounded: past `maxBytes` the old log is moved aside.
    private func rotateIfNeeded() {
        let size = (try? FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? NSNumber)?.intValue ?? 0
        guard size >= maxBytes else { return }

        let rotated = fileURL.appendingPathExtension("1")
        try? FileManager.default.removeItem(at: rotated)
        try? FileManager.default.moveItem(at: fileURL, to: rotated)
        FileManager.default.createFile(atPath: fileURL.path, contents: nil)
    }
}
