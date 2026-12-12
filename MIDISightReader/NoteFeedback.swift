//
//  NoteFeedback.swift
//  MIDISightReader
//
//  Motion curves for the note's answer feedback: a burst when correct, a
//  decaying shake when not. Pure math so it can be exercised off-device.
//

import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

struct NoteFeedback: Equatable {
    /// Horizontal displacement of the note head, in logical points.
    var offsetX: CGFloat = 0
    /// Scale applied around the note head's centre.
    var scale: CGFloat = 1
    /// Opacity of the note head and stem.
    var opacity: Double = 1
    /// Particle burst progress 0…1, or nil when no burst is playing.
    var burst: Double? = nil
    /// True once the effect has run its course.
    var isFinished: Bool = false
}

/// Duration of each effect, in seconds.
let correctBurstDuration: TimeInterval = 0.15
let incorrectShakeDuration: TimeInterval = 0.225

/// How long a correct answer is held before the next note is dealt. This is
/// both the debounce that stops a double-press scoring twice and the length of
/// the celebration — if they drift apart the burst is clipped mid-flight when
/// the bar advances.
let correctAnswerDebounce = Duration.seconds(correctBurstDuration)
/// Oscillation rate of the buzz. Kept as a frequency rather than a cycle count
/// so shortening the effect doesn't push it past what 60 fps can render.
let shakeFrequency: Double = 20

/// Motion for a note `elapsed` seconds into its feedback.
func noteFeedback(elapsed: TimeInterval, correct: Bool) -> NoteFeedback {
    let t = max(elapsed, 0)

    if correct {
        guard t < correctBurstDuration else {
            return NoteFeedback(scale: 0, opacity: 0, burst: 1, isFinished: true)
        }
        // Snap outward for the first fifth, then collapse into nothing.
        let p = t / correctBurstDuration
        let scale: CGFloat
        if p < 0.2 {
            scale = 1 + 0.35 * CGFloat(p / 0.2)
        } else {
            scale = 1.35 * CGFloat(1 - (p - 0.2) / 0.8)
        }
        return NoteFeedback(offsetX: 0,
                            scale: max(scale, 0),
                            opacity: 1 - p * p,
                            burst: p,
                            isFinished: false)
    }

    guard t < incorrectShakeDuration else {
        return NoteFeedback(isFinished: true)
    }
    // Amplitude decays to zero across the duration at a fixed buzz rate.
    let p = t / incorrectShakeDuration
    let decay = CGFloat(1 - p)
    let dx = CGFloat(sin(t * 2 * Double.pi * shakeFrequency)) * 5 * decay
    return NoteFeedback(offsetX: dx, scale: 1, opacity: 1, burst: nil, isFinished: false)
}
