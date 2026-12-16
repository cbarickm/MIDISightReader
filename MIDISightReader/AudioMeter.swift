//
//  AudioMeter.swift
//  MIDISightReader
//
//  Measures the loudest sample the output actually produced, so the log can say
//  whether the engine is rendering sound at all — the one thing engine state
//  cannot tell us.
//

import Foundation

/// Captures the peak level written by the render thread (the tap block) and read
/// from the main actor. Lock-protected because the two sides run concurrently.
final class AudioMeter: @unchecked Sendable {
    private let lock = NSLock()
    private var peak: Float = 0

    /// Called from the audio render thread with the peak of one buffer.
    func record(_ value: Float) {
        lock.lock()
        defer { lock.unlock() }
        if value > peak { peak = value }
    }

    /// The peak since the last read, then reset to zero.
    func take() -> Float {
        lock.lock()
        defer { lock.unlock() }
        let value = peak
        peak = 0
        return value
    }
}
