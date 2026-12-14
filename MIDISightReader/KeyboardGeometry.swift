//
//  KeyboardGeometry.swift
//  MIDISightReader
//
//  Where each of the 88 keys sits, in points, for a keyboard of a given width.
//

import Foundation

/// The full 88-key piano, A0 (MIDI 21) to C8 (108).
let pianoLowestNote: UInt32 = 21
let pianoHighestNote: UInt32 = 108

/// The five raised keys of every octave: C♯ D♯ F♯ G♯ A♯.
private let blackPitchClasses: Set<Int> = [1, 3, 6, 8, 10]

func isBlackKey(_ note: UInt32) -> Bool {
    blackPitchClasses.contains(Int(note % 12))
}

func isWhiteKey(_ note: UInt32) -> Bool {
    !isBlackKey(note)
}

/// Every white key, low to high.
var pianoWhiteNotes: [UInt32] {
    (pianoLowestNote...pianoHighestNote).filter(isWhiteKey)
}

/// Horizontal layout of the keyboard. Black keys are narrower, shorter, and
/// centred on the gap between the two white keys they sit between.
struct KeyboardGeometry {
    let width: Double
    let height: Double
    let whiteKeyWidth: Double

    /// Black keys are this fraction of a white key's width.
    static let blackKeyWidthRatio = 0.62
    /// Black keys are this fraction of a white key's height.
    static let blackKeyHeightRatio = 0.62

    init(width: Double, height: Double) {
        self.width = width
        self.height = height
        self.whiteKeyWidth = width / Double(pianoWhiteNotes.count)
    }

    /// Number of white keys below `note`.
    private func whitesBelow(_ note: UInt32) -> Int {
        guard note > pianoLowestNote else { return 0 }
        return (pianoLowestNote..<note).filter(isWhiteKey).count
    }

    /// Left edge, width and height of a key. Vertical origin is the top of the
    /// keyboard for every key; black keys stop short of the bottom.
    func frame(for note: UInt32) -> (x: Double, width: Double, height: Double) {
        if isBlackKey(note) {
            let keyWidth = whiteKeyWidth * Self.blackKeyWidthRatio
            let centre = Double(whitesBelow(note)) * whiteKeyWidth
            return (centre - keyWidth / 2, keyWidth, height * Self.blackKeyHeightRatio)
        }
        return (Double(whitesBelow(note)) * whiteKeyWidth, whiteKeyWidth, height)
    }

    /// The key a click at `x` lands on, or nil outside the keyboard. A black key
    /// wins over the white keys it overlaps, because it is drawn on top.
    func note(atX x: Double) -> UInt32? {
        guard x >= 0, x <= width else { return nil }
        for note in pianoLowestNote...pianoHighestNote where isBlackKey(note) {
            let key = frame(for: note)
            if x >= key.x, x <= key.x + key.width { return note }
        }
        let index = min(max(Int(x / whiteKeyWidth), 0), pianoWhiteNotes.count - 1)
        return pianoWhiteNotes[index]
    }
}
