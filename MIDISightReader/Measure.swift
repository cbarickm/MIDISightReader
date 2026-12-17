//
//  Measure.swift
//  MIDISightReader
//
//  The bar(s) of notes the player reads left to right. A random measure is
//  eight notes long, matching the streak length, so finishing a random bar and
//  completing a streak are the same event; a fixed passage can run longer
//  (the four-bar melodic passages are sixteen notes).
//

import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

struct Measure: Equatable {
    /// Notes in one measure. Kept equal to `StreakTracker.streakLength` so the
    /// two progress systems never drift apart.
    static let length = StreakTracker.streakLength

    /// Each step is one answer: a single note or a chord of simultaneous notes.
    private var stored: [[UInt32]] = []
    private var cursor = 0
    /// Where the player last clicked on the staff, and whether it was right.
    /// It lives with the bar so it cannot outlive the note it belongs to:
    /// advancing, restarting and dealing a new measure all clear it.
    private var mark: Int?
    private var markIsCorrect = true

    init() {}

    init(notes: [UInt32], index: Int = 0) {
        self.init(groups: notes.map { [$0] }, index: index)
    }

    init(groups: [[UInt32]], index: Int = 0) {
        stored = groups.map { $0.sorted() }
        cursor = stored.isEmpty ? 0 : min(max(index, 0), stored.count - 1)
    }

    /// Deals a new measure of `length` notes drawn from `pool`.
    static func random(from pool: Set<UInt32>,
                       using generator: inout some RandomNumberGenerator) -> Measure {
        guard let fallback = pool.randomElement(using: &generator) else { return Measure() }
        var notes: [UInt32] = []
        notes.reserveCapacity(length)
        for _ in 0..<length {
            notes.append(pool.randomElement(using: &generator) ?? fallback)
        }
        return Measure(notes: notes)
    }

    /// The steps in the bar: each is a single note or a chord.
    var groups: [[UInt32]] { stored }
    /// Flattened notes, for callers that only need the pitch set.
    var notes: [UInt32] { stored.flatMap { $0 } }
    var index: Int { cursor }

    /// The notes being answered together, or nil when no measure is dealt yet.
    var currentGroup: [UInt32]? {
        stored.indices.contains(cursor) ? stored[cursor] : stored.last
    }

    /// The note being answered, or nil when no measure is dealt yet. For a
    /// chord this is its lowest note; single-note callers use it unchanged.
    var currentNote: UInt32? { currentGroup?.first }

    /// True when the player is back at the start of the bar.
    var isAtStart: Bool { cursor == 0 }

    /// Steps still to come, including the current one.
    var remaining: Int { max(0, stored.count - cursor) }

    /// Position the player last placed, nil once the bar has moved on.
    var placedPosition: Int? { mark }
    var placedCorrect: Bool { markIsCorrect }

    /// Records a click for the note being answered.
    mutating func place(at position: Int, correct: Bool) {
        mark = position
        markIsCorrect = correct
    }

    /// Moves to the next note. Returns true when the measure is finished, in
    /// which case the caller deals a fresh one.
    mutating func advance() -> Bool {
        mark = nil
        guard !stored.isEmpty else { return false }
        guard cursor + 1 < stored.count else { return true }
        cursor += 1
        return false
    }

    /// Back to the first note of the same measure.
    mutating func restart() {
        mark = nil
        cursor = 0
    }
}

// MARK: - Barlines

/// Indices of the notes after which a barline falls. A bar only closes when the
/// notes played so far add up to a full bar, so an incomplete final bar gets no
/// closing line.
func barlineAfterIndices(noteCount: Int, beatsPerBar: Double, noteBeats: Double) -> [Int] {
    guard noteCount > 0, beatsPerBar > 0, noteBeats > 0 else { return [] }
    var bars: [Int] = []
    var beats = 0.0
    for index in 0..<noteCount {
        beats += noteBeats
        // Float accumulation needs the epsilon: 0.5 added eight times is not
        // exactly 4.0.
        if beats >= beatsPerBar - 1e-9 {
            bars.append(index)
            beats = 0
        }
    }
    return bars
}

/// Horizontal positions of those barlines, given where the notes are drawn.
/// An interior barline sits midway between the last note of one bar and the
/// first of the next; the closing line clears the final note and stops short
/// of the staff's right edge.
func barlineXPositions(noteCount: Int,
                       firstNoteX: CGFloat,
                       lastNoteX: CGFloat,
                       rightLimit: CGFloat,
                       beatsPerBar: Double,
                       noteBeats: Double,
                       endInset: CGFloat = 20) -> [CGFloat] {
    guard noteCount > 0 else { return [] }
    let step = noteCount > 1 ? (lastNoteX - firstNoteX) / CGFloat(noteCount - 1) : 0
    return barlineAfterIndices(noteCount: noteCount,
                               beatsPerBar: beatsPerBar,
                               noteBeats: noteBeats)
        .map { index in
            if index + 1 < noteCount {
                return firstNoteX + (CGFloat(index) + 0.5) * step
            }
            return min(lastNoteX + endInset, rightLimit)
        }
}
