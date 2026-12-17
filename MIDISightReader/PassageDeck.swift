//
//  PassageDeck.swift
//  MIDISightReader
//
//  Randomised, non-repeating order for a pool's pre-programmed passages.
//

import Foundation

/// Deals passage indices in a shuffled order without repeating any index until
/// the whole set has been used. When a cycle finishes, a fresh shuffle starts;
/// the first passage of the new cycle is kept different from the last passage
/// of the previous cycle so a passage never plays twice in a row.
struct PassageDeck {
    private var order: [Int] = []
    private var cursor = 0
    private var lastDealt: Int?

    /// Starts a new shuffled cycle for `count` passages.
    mutating func reset(count: Int, using generator: inout some RandomNumberGenerator) {
        order = Array(0..<max(0, count))
        order.shuffle(using: &generator)
        cursor = 0
        lastDealt = nil
    }

    /// Returns the next passage index, reshuffling only after every index in
    /// the current cycle has been dealt.
    mutating func next(count: Int, using generator: inout some RandomNumberGenerator) -> Int {
        guard count > 0 else { return 0 }
        if order.count != count || cursor >= order.count {
            var fresh = Array(0..<count)
            fresh.shuffle(using: &generator)
            if count > 1, let lastDealt, fresh.first == lastDealt {
                fresh.swapAt(0, 1)
            }
            order = fresh
            cursor = 0
        }
        let index = order[cursor]
        cursor += 1
        lastDealt = index
        return index
    }

    /// How many indices remain in the current cycle.
    var remaining: Int { max(0, order.count - cursor) }
}
