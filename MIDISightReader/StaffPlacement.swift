//
//  StaffPlacement.swift
//  MIDISightReader
//
//  Turning a click on the staff into a note, for place-the-note mode.
//

import Foundation

/// Diatonic position under a click at `y`, in the staff's logical coordinates
/// (after the canvas translation, before scaling). Clicks snap to the nearest
/// line or space, so the player does not have to be pixel-perfect.
///
/// Both staves share one pitch continuum — the bass staff's lowest line is
/// exactly twelve steps below the treble staff's — so a single formula covers
/// the whole canvas, including the gap between them.
func staffPositionForClick(atY y: Double,
                           trebleBottomY: Double,
                           spacing: Double,
                           trebleBottomPosition: Int = 2) -> Int {
    let steps = (trebleBottomY - y) / (spacing / 2)
    return trebleBottomPosition + Int(steps.rounded())
}

/// The white key at a diatonic position: the inverse of `staffPosition(for:)`.
/// Valid for every position the 88-key board can reach.
func naturalNote(atStaffPosition position: Int) -> UInt32 {
    let octaveOffset = Int((Double(position) / 7).rounded(.down))
    let step = position - octaveOffset * 7          // 0...6
    let semitones = [0, 2, 4, 5, 7, 9, 11]          // C D E F G A B
    let octave = 4 + octaveOffset
    let pitch = (octave + 1) * 12 + semitones[step]
    // A click far above or below the staves leaves the MIDI range; clamp so an
    // out-of-bounds click is simply a wrong answer, not a crash.
    return UInt32(max(0, min(127, pitch)))
}

/// The note a click places once the held accidental is applied. A♯ and B♭ sound
/// the same but are different answers, so the placement stays spelled.
func placedNote(atStaffPosition position: Int, accidental: NoteAccidental) -> UInt32 {
    let natural = Int(naturalNote(atStaffPosition: position))
    let pitch = natural + accidental.rawValue
    // A click far above or below the staves can run past the MIDI range; clamp
    // so an out-of-bounds click is simply a wrong answer, not a crash.
    return UInt32(max(0, min(127, pitch)))
}
