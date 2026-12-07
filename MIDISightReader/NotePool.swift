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

    var id: String { title }

    static let allPools: [NotePool] = [
        NotePool(title: "Middle C", notes: [60]),
        NotePool(title: "C-Position, RH", notes: [60, 62, 64, 65, 67]), // C4, D4, E4, F4, G4
        NotePool(title: "C-Position, LH", notes: [48, 50, 52, 53, 55]), // C3, D3, E3, F3, G3
        NotePool(title: "C-Position, Both Hands", notes: [60, 62, 64, 65, 67, 48, 50, 52, 53, 55]) // RH: C4–G4, LH: C3–G3
    ]
}
