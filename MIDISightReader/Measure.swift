//
//  Measure.swift
//  MIDISightReader
//
//  The bar of notes the player reads left to right. One measure is eight
//  notes long, matching the streak length, so finishing a measure and
//  completing a streak are the same event.
//

import Foundation

struct Measure: Equatable {
    /// Notes in one measure. Kept equal to `StreakTracker.streakLength` so the
    /// two progress systems never drift apart.
    static let length = StreakTracker.streakLength

    private var stored: [UInt32] = []
    private var cursor = 0

    init() {}

    init(notes: [UInt32], index: Int = 0) {
        stored = notes
        cursor = notes.isEmpty ? 0 : min(max(index, 0), notes.count - 1)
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

    var notes: [UInt32] { stored }
    var index: Int { cursor }

    /// The note being answered, or nil when no measure is dealt yet.
    var currentNote: UInt32? {
        stored.indices.contains(cursor) ? stored[cursor] : stored.last
    }

    /// True when the player is back at the start of the bar.
    var isAtStart: Bool { cursor == 0 }

    /// Notes still to come, including the current one.
    var remaining: Int { max(0, stored.count - cursor) }

    /// Moves to the next note. Returns true when the measure is finished, in
    /// which case the caller deals a fresh one.
    mutating func advance() -> Bool {
        guard !stored.isEmpty else { return false }
        guard cursor + 1 < stored.count else { return true }
        cursor += 1
        return false
    }

    /// Back to the first note of the same measure.
    mutating func restart() {
        cursor = 0
    }
}
