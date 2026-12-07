	//
//  NotePool.swift
//  MIDISightReader
//

private let midiNoteNames = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]

func midiNoteName(_ note: UInt32) -> String {
    let octave = Int(note / 12) - 1
    let name = midiNoteNames[Int(note % 12)]
    return "\(name)\(octave)"
}

// Returns diatonic step position relative to C4 (= 0).
// E4 (treble staff bottom line) = 2. Each step = half a staff-line-spacing.
func staffPosition(for note: UInt32) -> Int {
    let chromatic = Int(note % 12)
    let octave = Int(note / 12) - 1
    let diatonicInOctave: Int
    switch chromatic {
    case 0, 1:   diatonicInOctave = 0  // C / C#
    case 2, 3:   diatonicInOctave = 1  // D / D#
    case 4:      diatonicInOctave = 2  // E
    case 5, 6:   diatonicInOctave = 3  // F / F#
    case 7, 8:   diatonicInOctave = 4  // G / G#
    case 9, 10:  diatonicInOctave = 5  // A / A#
    case 11:     diatonicInOctave = 6  // B
    default:     diatonicInOctave = 0
    }
    return (octave - 4) * 7 + diatonicInOctave
}

struct NotePool: Identifiable, Hashable {
    let title: String
    let notes: Set<UInt32>
    /// How black keys in this pool are spelled. Drives both the accidental
    /// glyph on the staff and which keystroke counts as a correct answer.
    var spelling: SpellingPreference = .sharps

    var id: String { title }

    static let allPools: [NotePool] = [
        NotePool(title: "Middle C", notes: [60]),

        NotePool(title: "C-Position, RH", notes: [60, 62, 64, 65, 67]), // C4, D4, E4, F4, G4
        NotePool(title: "C-Position, LH", notes: [48, 50, 52, 53, 55]), // C3, D3, E3, F3, G3
        NotePool(title: "C-Position, Both Hands", notes: [60, 62, 64, 65, 67, 48, 50, 52, 53, 55]), // RH: C4–G4, LH: C3–G3

        // Range expansion: complete the octave one hand at a time, then together.
        NotePool(title: "C-Position, RH Octave", notes: [60, 62, 64, 65, 67, 69, 71, 72]), // C4–C5
        NotePool(title: "C-Position, LH Octave", notes: [48, 50, 52, 53, 55, 57, 59, 60]), // C3–C4
        NotePool(title: "C Major Scale, Both Hands",
                 notes: [48, 50, 52, 53, 55, 57, 59, 60, 62, 64, 65, 67, 69, 71, 72]), // C3–C5

        // Position shift: reading without the middle-C anchor.
        NotePool(title: "G Position, RH", notes: [67, 69, 71, 72, 74]), // G4, A4, B4, C5, D5
        NotePool(title: "G Position, LH", notes: [55, 57, 59, 60, 62]), // G3, A3, B3, C4, D4
        NotePool(title: "G Position, Both Hands", notes: [67, 69, 71, 72, 74, 55, 57, 59, 60, 62]),

        // First keys with accidentals.
        NotePool(title: "G Major, RH Octave",
                 notes: [67, 69, 71, 72, 74, 76, 78, 79]), // G4–G5, F♯
        NotePool(title: "F Position, RH", notes: [65, 67, 69, 70, 72], spelling: .flats) // F4, G4, A4, B♭4, C5
    ]
}
